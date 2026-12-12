<?php

namespace App\Controller\Api;

use App\Entity\User;
use Doctrine\DBAL\Exception\UniqueConstraintViolationException;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\Routing\Attribute\Route;

/**
 * Public sign-up endpoint used by the mobile application.
 *
 * It replaces the API Platform "Post" operation on User so that:
 *  - the password sent by the client is actually stored (hashed by UserListener),
 *  - a new account can never choose its own roles (always ROLE_USER),
 *  - an already used email returns 409, which the app displays as such.
 */
final class RegistrationController
{
    private const MIN_PASSWORD_LENGTH = 6;

    public function __construct(private readonly EntityManagerInterface $em)
    {
    }

    #[Route('/api/users', name: 'api_user_register', methods: ['POST'])]
    public function __invoke(Request $request): JsonResponse
    {
        $payload = json_decode($request->getContent(), true);
        if (!is_array($payload)) {
            return new JsonResponse(['error' => 'Invalid JSON payload.'], 400);
        }

        $email = is_string($payload['email'] ?? null) ? mb_strtolower(trim($payload['email'])) : '';
        $password = is_string($payload['password'] ?? null) ? $payload['password'] : '';
        $fullName = is_string($payload['fullName'] ?? null) ? trim($payload['fullName']) : '';

        $errors = [];
        if (false === filter_var($email, FILTER_VALIDATE_EMAIL)) {
            $errors['email'] = 'A valid email address is required.';
        }
        if (mb_strlen($password) < self::MIN_PASSWORD_LENGTH) {
            $errors['password'] = sprintf('The password must contain at least %d characters.', self::MIN_PASSWORD_LENGTH);
        }
        if ('' === $fullName) {
            $errors['fullName'] = 'The full name is required.';
        }
        if ([] !== $errors) {
            return new JsonResponse(['error' => 'Invalid registration data.', 'violations' => $errors], 422);
        }

        if (null !== $this->em->getRepository(User::class)->findOneBy(['email' => $email])) {
            return new JsonResponse(['error' => 'This email is already registered.'], 409);
        }

        $user = new User();
        $user->setEmail($email);
        $user->setFullName($fullName);
        // Plain password for now: UserListener hashes it on prePersist.
        $user->setPassword($password);

        try {
            $this->em->persist($user);
            $this->em->flush();
        } catch (UniqueConstraintViolationException) {
            return new JsonResponse(['error' => 'This email is already registered.'], 409);
        }

        return new JsonResponse([
            'id' => $user->getId(),
            'email' => $user->getEmail(),
            'fullName' => $user->getFullName(),
            'roles' => $user->getRoles(),
        ], 201);
    }
}
