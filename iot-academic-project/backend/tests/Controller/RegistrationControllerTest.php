<?php

namespace App\Tests\Controller;

use App\Controller\Api\RegistrationController;
use App\Entity\User;
use Doctrine\ORM\EntityManagerInterface;
use Doctrine\ORM\EntityRepository;
use PHPUnit\Framework\TestCase;
use Symfony\Component\HttpFoundation\Request;

final class RegistrationControllerTest extends TestCase
{
    public function testInvalidJsonReturns400(): void
    {
        $em = $this->createStub(EntityManagerInterface::class);

        $response = (new RegistrationController($em))($this->jsonRequest('not json'));

        self::assertSame(400, $response->getStatusCode());
    }

    public function testMissingFieldsReturn422(): void
    {
        $em = $this->createStub(EntityManagerInterface::class);

        $response = (new RegistrationController($em))(
            $this->jsonRequest(json_encode(['email' => 'bad', 'password' => '123', 'fullName' => ' ']))
        );

        self::assertSame(422, $response->getStatusCode());
        $body = json_decode((string) $response->getContent(), true);
        self::assertIsArray($body);
        self::assertArrayHasKey('email', $body['violations']);
        self::assertArrayHasKey('password', $body['violations']);
        self::assertArrayHasKey('fullName', $body['violations']);
    }

    public function testExistingEmailReturns409(): void
    {
        $repository = $this->createStub(EntityRepository::class);
        $repository->method('findOneBy')->willReturn(new User());

        $em = $this->createMock(EntityManagerInterface::class);
        $em->method('getRepository')->willReturn($repository);
        $em->expects(self::never())->method('persist');

        $response = (new RegistrationController($em))($this->validRequest());

        self::assertSame(409, $response->getStatusCode());
    }

    public function testValidDataCreatesUserWithDefaultRole(): void
    {
        $repository = $this->createStub(EntityRepository::class);
        $repository->method('findOneBy')->willReturn(null);

        $persisted = null;
        $em = $this->createMock(EntityManagerInterface::class);
        $em->method('getRepository')->willReturn($repository);
        $em->expects(self::once())->method('persist')->willReturnCallback(
            static function (object $entity) use (&$persisted): void {
                $persisted = $entity;
            }
        );
        $em->expects(self::once())->method('flush');

        $response = (new RegistrationController($em))($this->validRequest());

        self::assertSame(201, $response->getStatusCode());
        self::assertInstanceOf(User::class, $persisted);
        self::assertSame('ahmed@example.com', $persisted->getEmail());
        self::assertSame('Ahmed Ben Ali', $persisted->getFullName());
        self::assertSame(['ROLE_USER'], $persisted->getRoles());
    }

    private function validRequest(): Request
    {
        return $this->jsonRequest((string) json_encode([
            'fullName' => 'Ahmed Ben Ali',
            'email' => ' Ahmed@Example.com ',
            'password' => 'secret123',
            'roles' => ['ROLE_ADMIN'],
        ]));
    }

    private function jsonRequest(string|false $content): Request
    {
        return new Request(server: ['CONTENT_TYPE' => 'application/ld+json'], content: (string) $content);
    }
}
