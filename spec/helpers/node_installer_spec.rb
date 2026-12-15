require "spec_helper"

describe LanguagePack::Helpers::NodeInstaller do
  describe "#install" do
    LanguagePack::Base::KNOWN_ARCHITECTURES.each do |arch|
      it "should extract a node binary on #{arch}" do
        Dir.mktmpdir do |dir|
          Dir.chdir(dir) do
            report = HerokuBuildReport.dev_null
            installer = LanguagePack::Helpers::NodeInstaller.new(arch: "arm64", report: report)
            installer.install
            expect(report.data).to eq("js.node_version" => installer.version)

            expect(File.exist?("node")).to be(true)
          end
        end
      end
    end
  end
end
