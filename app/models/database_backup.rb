require "open3"

# Dumps the primary database, gzipped, to the app's storage bucket.
# Old dumps expire via an S3 lifecycle rule on the db-backups/ prefix.
class DatabaseBackup
  class Error < StandardError; end

  # MariaDB client against MySQL 8's self-signed cert on the Docker network.
  DUMP_FLAGS = %w[--skip-ssl-verify-server-cert --single-transaction --no-tablespaces --routines --triggers].freeze

  def call
    Tempfile.create([ "backup", ".sql.gz" ]) do |file|
      dump_to(file.path)
      upload(file.path)
    end
  end

  def key
    @key ||= "db-backups/#{config[:database]}-#{Time.current.utc.strftime('%Y%m%dT%H%M%SZ')}.sql.gz"
  end

  private

  def config
    @config ||= ActiveRecord::Base.connection_db_config.configuration_hash
  end

  def dump_command
    [ { "MYSQL_PWD" => config[:password].to_s }, "mysqldump", *DUMP_FLAGS,
      "--host=#{config[:host]}", "--user=#{config[:username]}", config[:database] ]
  end

  def dump_to(path)
    statuses = Open3.pipeline(dump_command, "gzip", out: path)
    raise Error, "mysqldump to #{key} failed" unless statuses.all?(&:success?)
  end

  def upload(path)
    File.open(path, "rb") { |io| ActiveStorage::Blob.service.upload(key, io) }
  end
end
