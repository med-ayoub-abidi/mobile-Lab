<?php

namespace App\Entity;

use ApiPlatform\Metadata\ApiResource;
use App\Repository\MeasurementRepository;
use Doctrine\DBAL\Types\Types;
use Doctrine\ORM\Mapping as ORM;

#[ORM\Entity(repositoryClass: MeasurementRepository::class)]
#[ORM\Table(name: 'measurements')]
#[ORM\UniqueConstraint(name: 'UNIQ_MEASUREMENT_SENSOR_TIME', columns: ['sensor_id', 'measured_at'])]
#[ORM\Index(name: 'IDX_MEASUREMENT_SENSOR', columns: ['sensor_id'])]
#[ApiResource(
    order: ['measuredAt' => 'DESC'],
)]
class Measurement
{
    #[ORM\Id]
    #[ORM\GeneratedValue]
    #[ORM\Column]
    private ?int $id = null;

    // Envoyer depuis l'ESP32 : "sensor": "/api/sensors/1"
    // API Platform charge le Sensor existant depuis la base.
    #[ORM\ManyToOne(inversedBy: 'measurements')]
    #[ORM\JoinColumn(name: 'sensor_id', referencedColumnName: 'id', nullable: false, onDelete: 'CASCADE')]
    private ?Sensor $sensor = null;

    #[ORM\Column(type: Types::FLOAT)]
    private ?float $value = null;

    #[ORM\Column(type: Types::DATETIMETZ_IMMUTABLE)]
    private ?\DateTimeImmutable $measuredAt = null;

    #[ORM\Column(type: Types::DATETIMETZ_IMMUTABLE, options: ['default' => 'CURRENT_TIMESTAMP'])]
    private ?\DateTimeImmutable $createdAt = null;

    public function __construct()
    {
        $this->createdAt = new \DateTimeImmutable();
    }

    public function getId(): ?int
    {
        return $this->id;
    }

    public function getSensor(): ?Sensor
    {
        return $this->sensor;
    }

    public function setSensor(?Sensor $sensor): static
    {
        $this->sensor = $sensor;

        return $this;
    }

    // Lecture seule : affiche l'id du capteur dans les reponses
    public function getSensorId(): ?int
    {
        return $this->sensor?->getId();
    }

    public function getValue(): ?float
    {
        return $this->value;
    }

    public function setValue(float $value): static
    {
        $this->value = $value;

        return $this;
    }

    public function getMeasuredAt(): ?\DateTimeImmutable
    {
        return $this->measuredAt;
    }

    public function setMeasuredAt(\DateTimeImmutable $measuredAt): static
    {
        $this->measuredAt = $measuredAt;

        return $this;
    }

    public function getCreatedAt(): ?\DateTimeImmutable
    {
        return $this->createdAt;
    }
}
