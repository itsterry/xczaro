class DatabaseBackupJob < ApplicationJob
  queue_as :default

  def perform
    DatabaseBackup.new.call
  end
end
