<?php

declare(strict_types=1);

namespace DoctrineMigrations;

use Doctrine\DBAL\Schema\Schema;
use Doctrine\Migrations\AbstractMigration;

final class Version20261130000000 extends AbstractMigration
{
    public function getDescription(): string
    {
        return 'Align users, devices, sensors, measurements, and commands with the IoT domain model';
    }

    public function up(Schema $schema): void
    {
        // USERS: password_hash, roles, full_name, created_at
        $this->addSql('ALTER TABLE "user" RENAME COLUMN password TO password_hash');
        $this->addSql('ALTER TABLE "user" ADD roles JSON DEFAULT NULL');
        $this->addSql("UPDATE \"user\" SET roles = '[]' WHERE roles IS NULL");
        $this->addSql('ALTER TABLE "user" ALTER COLUMN roles SET NOT NULL');
        $this->addSql('ALTER TABLE "user" ADD full_name VARCHAR(255) DEFAULT NULL');
        $this->addSql("UPDATE \"user\" SET full_name = NULLIF(TRIM(CONCAT(COALESCE(firstname, ''), ' ', COALESCE(lastname, ''))), '')");
        $this->addSql('UPDATE "user" SET full_name = email WHERE full_name IS NULL');
        $this->addSql('ALTER TABLE "user" ALTER COLUMN full_name SET NOT NULL');
        $this->addSql('ALTER TABLE "user" DROP COLUMN firstname');
        $this->addSql('ALTER TABLE "user" DROP COLUMN lastname');
        $this->addSql('ALTER TABLE "user" ADD created_at TIMESTAMP(0) WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL');
        $this->addSql('CREATE UNIQUE INDEX IF NOT EXISTS UNIQ_IDENTIFIER_EMAIL ON "user" (email)');

        // DEVICES: owner
        $this->addSql('ALTER TABLE device ADD user_id INT DEFAULT NULL');
        $this->addSql('ALTER TABLE device ADD CONSTRAINT FK_DEVICE_USER FOREIGN KEY (user_id) REFERENCES "user" (id) ON DELETE SET NULL NOT DEFERRABLE INITIALLY IMMEDIATE');
        $this->addSql('CREATE INDEX IF NOT EXISTS IDX_DEVICE_USER ON device (user_id)');

        // SENSORS: parent device
        $this->addSql('ALTER TABLE sensor ADD device_id INT DEFAULT NULL');
        $this->addSql('ALTER TABLE sensor ADD CONSTRAINT FK_SENSOR_DEVICE FOREIGN KEY (device_id) REFERENCES device (id) ON DELETE CASCADE NOT DEFERRABLE INITIALLY IMMEDIATE');
        $this->addSql('CREATE INDEX IF NOT EXISTS IDX_SENSOR_DEVICE ON sensor (device_id)');

        // MEASUREMENTS: sensor relation
        $this->addSql('ALTER TABLE measurements ALTER COLUMN created_at SET DEFAULT CURRENT_TIMESTAMP');
        $this->addSql('UPDATE measurements SET created_at = CURRENT_TIMESTAMP WHERE created_at IS NULL');
        $this->addSql('ALTER TABLE measurements ALTER COLUMN created_at SET NOT NULL');
        $this->addSql('ALTER TABLE measurements ADD CONSTRAINT FK_MEASUREMENT_SENSOR FOREIGN KEY (sensor_id) REFERENCES sensor (id) ON DELETE CASCADE NOT DEFERRABLE INITIALLY IMMEDIATE');
        $this->addSql('CREATE INDEX IF NOT EXISTS IDX_MEASUREMENT_SENSOR ON measurements (sensor_id)');
        $this->addSql('CREATE UNIQUE INDEX IF NOT EXISTS UNIQ_MEASUREMENT_SENSOR_TIME ON measurements (sensor_id, measured_at)');

        // COMMANDS: target device and creating user
        $this->addSql('ALTER TABLE command ADD device_id INT DEFAULT NULL');
        $this->addSql('ALTER TABLE command ADD created_by INT DEFAULT NULL');
        $this->addSql('ALTER TABLE command ADD CONSTRAINT FK_COMMAND_DEVICE FOREIGN KEY (device_id) REFERENCES device (id) ON DELETE CASCADE NOT DEFERRABLE INITIALLY IMMEDIATE');
        $this->addSql('ALTER TABLE command ADD CONSTRAINT FK_COMMAND_USER FOREIGN KEY (created_by) REFERENCES "user" (id) ON DELETE SET NULL NOT DEFERRABLE INITIALLY IMMEDIATE');
        $this->addSql('CREATE INDEX IF NOT EXISTS IDX_COMMAND_DEVICE ON command (device_id)');
        $this->addSql('CREATE INDEX IF NOT EXISTS IDX_COMMAND_CREATED_BY ON command (created_by)');
    }

    public function down(Schema $schema): void
    {
        // COMMANDS
        $this->addSql('DROP INDEX IF EXISTS IDX_COMMAND_CREATED_BY');
        $this->addSql('DROP INDEX IF EXISTS IDX_COMMAND_DEVICE');
        $this->addSql('ALTER TABLE command DROP CONSTRAINT IF EXISTS FK_COMMAND_USER');
        $this->addSql('ALTER TABLE command DROP CONSTRAINT IF EXISTS FK_COMMAND_DEVICE');
        $this->addSql('ALTER TABLE command DROP COLUMN created_by');
        $this->addSql('ALTER TABLE command DROP COLUMN device_id');

        // MEASUREMENTS
        $this->addSql('DROP INDEX IF EXISTS IDX_MEASUREMENT_SENSOR');
        $this->addSql('ALTER TABLE measurements DROP CONSTRAINT IF EXISTS FK_MEASUREMENT_SENSOR');

        // SENSORS
        $this->addSql('DROP INDEX IF EXISTS IDX_SENSOR_DEVICE');
        $this->addSql('ALTER TABLE sensor DROP CONSTRAINT IF EXISTS FK_SENSOR_DEVICE');
        $this->addSql('ALTER TABLE sensor DROP COLUMN device_id');

        // DEVICES
        $this->addSql('DROP INDEX IF EXISTS IDX_DEVICE_USER');
        $this->addSql('ALTER TABLE device DROP CONSTRAINT IF EXISTS FK_DEVICE_USER');
        $this->addSql('ALTER TABLE device DROP COLUMN user_id');

        // USERS
        $this->addSql('ALTER TABLE "user" DROP COLUMN created_at');
        $this->addSql('ALTER TABLE "user" ADD firstname VARCHAR(255) DEFAULT NULL');
        $this->addSql('ALTER TABLE "user" ADD lastname VARCHAR(255) DEFAULT NULL');
        $this->addSql('UPDATE "user" SET firstname = full_name');
        $this->addSql('ALTER TABLE "user" DROP COLUMN full_name');
        $this->addSql('ALTER TABLE "user" DROP COLUMN roles');
        $this->addSql('ALTER TABLE "user" RENAME COLUMN password_hash TO password');
    }
}
