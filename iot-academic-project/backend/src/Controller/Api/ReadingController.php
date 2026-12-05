<?php

namespace App\Controller\Api;

use App\Entity\Device;
use App\Entity\Sensor;
use App\Entity\SensorReading;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\Routing\Attribute\Route;

class ReadingController extends AbstractController
{
    #[Route('/api/readings', name: 'api_reading_create', methods: ['POST'])]
    public function create(Request $request, EntityManagerInterface $em): JsonResponse
    {
        $payload = json_decode($request->getContent(), true);

        if (!is_array($payload)) {
            return new JsonResponse(['error' => 'Invalid JSON payload.'], 400);
        }

        $token = $payload['deviceToken'] ?? null;
        if (!is_string($token) || '' === $token) {
            return new JsonResponse(['error' => 'deviceToken is required.'], 400);
        }

        $device = $em->getRepository(Device::class)->findOneBy(['apiTokenHash' => md5($token)]);
        if (null === $device || !$device->isActive()) {
            return new JsonResponse(['error' => 'Invalid or inactive device token.'], 401);
        }

        $sensorRef = $payload['sensor'] ?? null;
        if (!is_int($sensorRef) && !is_string($sensorRef)) {
            return new JsonResponse(['error' => 'sensor must be an id or a type.'], 400);
        }

        $sensorRepository = $em->getRepository(Sensor::class);
        if (is_int($sensorRef) || ctype_digit($sensorRef)) {
            $sensor = $sensorRepository->find((int) $sensorRef);
        } else {
            $sensor = $sensorRepository->findOneBy(['type' => $sensorRef]);
        }

        if (null === $sensor) {
            return new JsonResponse(['error' => 'Unknown sensor.'], 404);
        }

        $value = $payload['value'] ?? null;
        if (!is_int($value) && !is_float($value)) {
            return new JsonResponse(['error' => 'value must be numeric.'], 400);
        }

        $value = (float) $value;
        if (!is_finite($value)) {
            return new JsonResponse(['error' => 'value must be finite.'], 400);
        }

        $reading = new SensorReading();
        $reading->setDevice($device);
        $reading->setSensor($sensor);
        $reading->setValue($value);

        $device->setLastSeenAt(new \DateTimeImmutable());

        $em->persist($reading);
        $em->flush();

        return new JsonResponse([
            'id' => $reading->getId(),
            'device' => $device->getName(),
            'sensor' => $sensor->getType(),
            'value' => $value,
            'recordedAt' => $reading->getRecordedAt()->format(\DateTimeInterface::ATOM),
        ], 201);
    }
}
