# frozen_string_literal: true

require "json"
require "pathname"

module LanguagePack
  module Helpers
    # Records how an app's front-end assets will be built: asset gems, JS lockfiles,
    # and package manager binaries on PATH.
    #
    # Asset gems (jsbundling-rails, cssbundling-rails, shakapacker, vite_ruby, ...) each pick a
    # package manager themselves during `assets:precompile`, using different rules that change
    # between gem versions. We capture their inputs rather than guessing a single answer.
    class JsBuildReport
      ASSET_GEMS = %w[
        webpacker
        shakapacker
        jsbundling-rails
        cssbundling-rails
        vite_rails
        vite_ruby
        importmap-rails
        tailwindcss-rails
        dartsass-rails
        sprockets
        propshaft
      ].freeze

      LOCKFILES = {
        "npm" => %w[package-lock.json],
        "yarn" => %w[yarn.lock],
        "pnpm" => %w[pnpm-lock.yaml],
        "bun" => %w[bun.lock bun.lockb]
      }.freeze

      def self.call(app_path:, bundler:, report:, node_source:, yarn_source:, path: ENV["PATH"])
        app_path = Pathname(app_path)
        metrics = {}

        ASSET_GEMS.each do |name|
          metrics["gem.#{name.tr("-", "_")}_version"] = bundler.gem_version(name)&.to_s
        end

        package_json = app_path.join("package.json")
        metrics["js.package_json"] = package_json.exist?
        metrics["js.package_manager_request"] = package_manager_field(package_json)

        LOCKFILES.each do |tool, files|
          metrics["js.lockfile.#{tool}"] = files.any? { |file| app_path.join(file).exist? }
          metrics["js.on_path.#{tool}"] = on_path?(tool, path)
        end

        metrics["js.node_source"] = node_source
        metrics["js.yarn_source"] = yarn_source
        metrics["js.node_version"] = version_of("node", path)
        metrics["js.yarn_version"] = version_of("yarn", path)

        report.capture(metrics)
      end

      def self.package_manager_field(package_json)
        return nil unless package_json.exist?

        value = JSON.parse(package_json.read)["packageManager"]
        value.is_a?(String) ? value : nil
      rescue JSON::ParserError, TypeError
        nil
      end

      def self.on_path?(tool, path)
        !executable_path(tool, path).nil?
      end

      def self.executable_path(tool, path)
        path.to_s.split(File::PATH_SEPARATOR)
          .map { |dir| File.join(dir, tool) }
          .find { |file| File.file?(file) && File.executable?(file) }
      end

      # Runs the resolved executable directly; `PATH` is still passed through because
      # scripts like `yarn` find `node` via `#!/usr/bin/env node`.
      def self.version_of(tool, path)
        executable = executable_path(tool, path)
        return nil if executable.nil?

        out = IO.popen({"PATH" => path}, [executable, "--version"], err: File::NULL, &:read).to_s.strip
        ($?.success? && !out.empty?) ? out : nil
      rescue SystemCallError
        nil
      end
    end
  end
end
