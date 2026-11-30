require "rails_helper"

RSpec.describe DatabaseBackupJob do
  it "runs a database backup" do
    backup = instance_double(DatabaseBackup, call: true)
    allow(DatabaseBackup).to receive(:new).and_return(backup)
    described_class.perform_now
    expect(backup).to have_received(:call)
  end
end
