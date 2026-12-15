# frozen_string_literal: true

require "json"
require "pathname"

module LanguagePack
  module Helpers
    # Records how an app's front-end assets will be built: asset gems, the JS lockfile,
    # and the package.json `packageManager` field. Node.js/Yarn versions are reported by their installers.
    #
    # Asset gems (jsbundling-rails, cssbundling-rails, shakapacker, vite_ruby, ...) each pick a
    # package manager themselves during `assets:precompile`, using different rules that change
    # between gem versions. We capture their inputs rather than guessing a single answer.
    #
    # Example:
    #
    #   JsBuildReport.new(
    #     app_path: app_path,
    #     bundler: bundler,
    #     report: report
    #   ).call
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

      def initialize(app_path:, bundler:, report:)
        @app_path = Pathname(app_path)
        @bundler = bundler
        @report = report
      end

      def call
        # `js.*` keys are only reported when they have a value
        js_metrics = {
          "js.lockfile" => lockfile,
          "js.package_manager_request" => package_manager_request
        }.compact

        @report.capture(gem_metrics.merge(js_metrics))
      end

      private

      def gem_metrics
        ASSET_GEMS.to_h do |name|
          ["gem.#{name.tr("-", "_")}_version", @bundler.gem_version(name)&.to_s]
        end
      end

      # A malformed package.json surfaces later in the build (asset compilation or `heroku/nodejs`),
      # so we don't fail or record anything extra here.
      def package_manager_request
        package_json = @app_path.join("package.json")
        return nil unless package_json.exist?

        contents = JSON.parse(package_json.read)
        value = contents["packageManager"] if contents.is_a?(Hash)
        # Invalid UTF-8 would raise when the report serializes it, failing the build
        value if value.is_a?(String) && value.valid_encoding?
      rescue JSON::ParserError
        nil
      end

      # @return [String, nil] `npm`, `yarn`, `pnpm`, `bun`, `multiple`, or nil when there is no lockfile
      def lockfile
        found = LOCKFILES.select { |_tool, files| files.any? { |file| @app_path.join(file).exist? } }.keys
        (found.length > 1) ? "multiple" : found.first
      end
    end
  end
end
