<?php

namespace Tests\Feature\Api\V1;

use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/** AC-11: every protected endpoint without credentials returns 401 UNAUTHENTICATED. */
class ProtectedRoutesTest extends TestCase
{
    /**
     * @return array<string, array{0: string, 1: string}>
     */
    public static function protectedRoutes(): array
    {
        return [
            'me' => ['GET', '/api/v1/auth/me'],
            'logout' => ['POST', '/api/v1/auth/logout'],
            'dashboard summary' => ['GET', '/api/v1/dashboard/summary'],
            'list departments' => ['GET', '/api/v1/departments'],
            'show department' => ['GET', '/api/v1/departments/1'],
            'create department' => ['POST', '/api/v1/departments'],
            'update department' => ['PUT', '/api/v1/departments/1'],
            'delete department' => ['DELETE', '/api/v1/departments/1'],
            'list employees' => ['GET', '/api/v1/employees'],
            'show employee' => ['GET', '/api/v1/employees/1'],
            'create employee' => ['POST', '/api/v1/employees'],
            'update employee' => ['PUT', '/api/v1/employees/1'],
            'delete employee' => ['DELETE', '/api/v1/employees/1'],
        ];
    }

    #[Test]
    #[DataProvider('protectedRoutes')]
    public function requests_without_credentials_are_401(string $method, string $uri): void
    {
        $this->json($method, $uri)->assertUnauthorized()->assertExactJson(['message' => 'Unauthenticated.', 'code' => 'UNAUTHENTICATED']);
    }
}
