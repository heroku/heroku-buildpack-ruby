require "spec_helper"

describe LanguagePack::Helpers::JsBuildReport do
  def fake_bundler(gems)
    Object.new.tap do |bundler|
      bundler.define_singleton_method(:gem_version) { |name| gems[name] && Gem::Version.new(gems[name]) }
    end
  end

  def write_executable(dir, name, script)
    path = dir.join(name)
    path.write("#!/bin/sh\n#{script}\n")
    path.chmod(0o755)
  end

  it "captures asset gems, package.json, lockfiles, and JS binaries" do
    Dir.mktmpdir do |app_dir|
      Dir.mktmpdir do |bin_dir|
        app_path = Pathname(app_dir)
        bin_path = Pathname(bin_dir)
        app_path.join("package.json").write({packageManager: "yarn@1.22.22"}.to_json)
        app_path.join("yarn.lock").write("")
        app_path.join("bun.lockb").write("")
        write_executable(bin_path, "node", "echo v24.11.0")
        write_executable(bin_path, "yarn", "echo 1.22.22")

        report = HerokuBuildReport.dev_null
        described_class.call(
          app_path: app_path,
          bundler: fake_bundler({"jsbundling-rails" => "1.3.1", "propshaft" => "1.1.0"}),
          report: report,
          node_source: "nodejs_buildpack",
          yarn_source: "ruby_buildpack",
          path: bin_path.to_s
        )

        expect(report.data).to eq(
          "gem.webpacker_version" => nil,
          "gem.shakapacker_version" => nil,
          "gem.jsbundling_rails_version" => "1.3.1",
          "gem.cssbundling_rails_version" => nil,
          "gem.vite_rails_version" => nil,
          "gem.vite_ruby_version" => nil,
          "gem.importmap_rails_version" => nil,
          "gem.tailwindcss_rails_version" => nil,
          "gem.dartsass_rails_version" => nil,
          "gem.sprockets_version" => nil,
          "gem.propshaft_version" => "1.1.0",
          "js.package_json" => true,
          "js.package_manager_request" => "yarn@1.22.22",
          "js.lockfile.npm" => false,
          "js.on_path.npm" => false,
          "js.lockfile.yarn" => true,
          "js.on_path.yarn" => true,
          "js.lockfile.pnpm" => false,
          "js.on_path.pnpm" => false,
          "js.lockfile.bun" => true,
          "js.on_path.bun" => false,
          "js.node_source" => "nodejs_buildpack",
          "js.yarn_source" => "ruby_buildpack",
          "js.node_version" => "v24.11.0",
          "js.yarn_version" => "1.22.22"
        )
      end
    end
  end

  it "handles an app with no JS at all" do
    Dir.mktmpdir do |app_dir|
      report = HerokuBuildReport.dev_null
      described_class.call(
        app_path: app_dir,
        bundler: fake_bundler({}),
        report: report,
        node_source: "none",
        yarn_source: "none",
        path: ""
      )

      expect(report.data).to include(
        "js.package_json" => false,
        "js.package_manager_request" => nil,
        "js.lockfile.yarn" => false,
        "js.on_path.npm" => false,
        "js.node_version" => nil,
        "js.yarn_version" => nil
      )
    end
  end

  it "ignores a package.json it cannot parse" do
    Dir.mktmpdir do |app_dir|
      ["{not json", "[]", {packageManager: 1}.to_json].each do |contents|
        Pathname(app_dir).join("package.json").write(contents)
        expect(described_class.package_manager_field(Pathname(app_dir).join("package.json"))).to be_nil
      end
    end
  end

  it "reports nil when a version command fails" do
    Dir.mktmpdir do |bin_dir|
      write_executable(Pathname(bin_dir), "node", "exit 1")
      expect(described_class.version_of("node", bin_dir)).to be_nil
    end
  end
end
