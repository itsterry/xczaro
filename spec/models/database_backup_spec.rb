require "rails_helper"

RSpec.describe DatabaseBackup do
  subject(:backup) { described_class.new }

  let(:service) { ActiveStorage::Blob.service }
  let(:status) { instance_double(Process::Status, success?: true) }

  before do
    travel_to Time.utc(2026, 11, 30, 3, 0, 0)
    allow(Open3).to receive(:pipeline) do |*_commands, out:|
      File.write(out, "dump")
      [ status, status ]
    end
  end

  after { service.delete(backup.key) }

  describe "#call" do
    it "dumps the primary database through gzip" do
      backup.call
      expect(Open3).to have_received(:pipeline)
        .with(array_including("mysqldump", "--single-transaction", "xczaro_test"), "gzip", out: kind_of(String))
    end

    it "passes the password through the environment, not argv" do
      backup.call
      expect(Open3).to have_received(:pipeline)
        .with(array_including(hash_including("MYSQL_PWD")), any_args)
    end

    it "uploads the dump to the storage service under the backup key" do
      backup.call
      expect(service.download(backup.key)).to eq("dump")
    end

    context "when mysqldump fails" do
      let(:failed) { instance_double(Process::Status, success?: false) }

      before { allow(Open3).to receive(:pipeline).and_return([ failed, status ]) }

      it "raises without uploading" do
        expect { backup.call }.to raise_error(DatabaseBackup::Error, /mysqldump/)
        expect(service.exist?(backup.key)).to be(false)
      end
    end
  end

  describe "#key" do
    it "names the dump after the database and UTC time under db-backups/" do
      expect(backup.key).to eq("db-backups/xczaro_test-20261130T030000Z.sql.gz")
    end
  end
end
