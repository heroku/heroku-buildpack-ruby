require "spec_helper"

describe LanguagePack::Helpers::YarnInstaller do
  describe "#install" do
    it "should extract the yarn package" do
      Dir.mktmpdir do |dir|
        Dir.chdir(dir) do
          report = HerokuBuildReport.dev_null
          installer = LanguagePack::Helpers::YarnInstaller.new(report: report)
          installer.install
          expect(report.data).to eq("js.yarn_version" => installer.version)

          # webpacker gem checks for yarnpkg
          # https://github.com/rails/webpacker/blob/master/lib/install/bin/yarn.tt#L5
          expect(File.exist?("yarn-v#{installer.version}/bin/yarnpkg")).to be(true)
        end
      end
    end
  end
end
