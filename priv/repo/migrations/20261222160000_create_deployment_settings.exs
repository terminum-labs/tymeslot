defmodule Tymeslot.Repo.Migrations.CreateDeploymentSettings do
  use Ecto.Migration

  def change do
    create table(:deployment_settings, primary_key: false) do
      add :id, :integer, primary_key: true
      add :session_key, :text, null: false
      add :data_key, :text, null: false
      add :public_origin, :text
      add :setup_code_hash, :binary
      add :expires_at, :utc_datetime
      add :claimed_at, :utc_datetime
    end
  end
end
