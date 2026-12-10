require "spec_helper"

describe LanguagePack::Helpers::JsBuildReport do
  def fake_bundler(gems)
    Object.new.tap do |bundler|
      bundler.define_singleton_method(:gem_version) { |name| gems[name] && Gem::Version.new(gems[name]) }
    end
  end

  def report_for(app_path:, gems: {}, node_version: nil, yarn_version: nil)
    report = HerokuBuildReport.dev_null
    described_class.new(
      app_path: app_path,
      bundler: fake_bundler(gems),
      report: report,
      node_version: node_version,
      yarn_version: yarn_version
    ).call
    report.data
  end

  def js_keys(data)
    data.select { |key, _| key.start_with?("js.") }
  end

  it "captures asset gems, the lockfile, packageManager, and installed versions" do
    Dir.mktmpdir do |app_dir|
      app_path = Pathname(app_dir)
      app_path.join("package.json").write({packageManager: "yarn@1.22.22"}.to_json)
      app_path.join("yarn.lock").write("")

      data = report_for(
        app_path: app_path,
        gems: {"jsbundling-rails" => "1.3.1", "propshaft" => "1.1.0"},
        node_version: "24.11.0",
        yarn_version: "1.22.22"
      )

      expect(data).to eq(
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
        "js.lockfile" => "yarn",
        "js.package_manager_request" => "yarn@1.22.22",
        "js.node_version" => "24.11.0",
        "js.yarn_version" => "1.22.22"
      )
    end
  end

  it "omits js keys that have no value" do
    Dir.mktmpdir do |app_dir|
      expect(js_keys(report_for(app_path: app_dir))).to eq({})
    end
  end

  it "reports each lockfile, or multiple" do
    {
      %w[package-lock.json] => "npm",
      %w[yarn.lock] => "yarn",
      %w[pnpm-lock.yaml] => "pnpm",
      %w[bun.lock] => "bun",
      %w[bun.lockb] => "bun",
      %w[bun.lock bun.lockb] => "bun",
      %w[yarn.lock package-lock.json] => "multiple"
    }.each do |files, expected|
      Dir.mktmpdir do |app_dir|
        files.each { |file| Pathname(app_dir).join(file).write("") }

        expect(report_for(app_path: app_dir)["js.lockfile"]).to eq(expected)
      end
    end
  end

  it "ignores a package.json it cannot read a packageManager from" do
    Dir.mktmpdir do |app_dir|
      package_json = Pathname(app_dir).join("package.json")
      ["{not json", "[]", {packageManager: 1}.to_json].each do |contents|
        package_json.write(contents)

        expect(js_keys(report_for(app_path: app_dir))).to eq({})
      end
    end
  end
end
