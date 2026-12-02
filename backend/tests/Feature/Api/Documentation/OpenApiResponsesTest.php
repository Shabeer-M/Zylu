<?php

namespace Tests\Feature\Api\Documentation;

use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use App\Infrastructure\Persistence\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\HttpFoundation\Response;
use Tests\Support\OpenApi\OpenApiDocument;
use Tests\TestCase;

/**
 * Real responses from the running application are validated against the schemas in openapi.yaml,
 * so the published documentation cannot drift from the actual behaviour.
 */
class OpenApiResponsesTest extends TestCase
{
    use RefreshDatabase;

    private OpenApiDocument $spec;

    protected function setUp(): void
    {
        parent::setUp();
        $this->spec = new OpenApiDocument;
    }

    /**
     * @param  TestResponse<Response>  $response
     */
    private function assertDocumented(TestResponse $response, string $path, string $method, int $status): void
    {
        $response->assertStatus($status);
        $schema = $this->spec->responseSchema($path, $method, $status);

        if ($status === 204) {
            $this->assertSame('', (string) $response->getContent());

            return;
        }

        $this->assertNotNull($schema, "{$method} {$path} {$status} documents a body schema");
        $this->assertSame([], $this->spec->validate($response->json(), $schema), "{$method} {$path} {$status} does not match the documentation");
    }

    private function signIn(): void
    {
        Sanctum::actingAs(User::factory()->create());
    }

    #[Test]
    public function login_me_and_logout_responses_match_the_documentation(): void
    {
        User::factory()->create(['email' => 'admin@example.com', 'password' => 'Correct-Horse-Battery-42']);
        $body = ['email' => 'admin@example.com', 'password' => 'Correct-Horse-Battery-42', 'device_name' => 'pixel-8'];

        $login = $this->postJson('/api/v1/auth/login', $body);
        $this->assertDocumented($login, '/auth/login', 'post', 200);
        $this->assertNotNull($login->json('data.token'), 'Token mode returns a token.');

        $this->assertDocumented($this->postJson('/api/v1/auth/login', [...$body, 'password' => 'wrong-password-1']), '/auth/login', 'post', 401);
        $this->assertDocumented($this->postJson('/api/v1/auth/login', ['email' => 'admin@example.com', 'password' => 'x']), '/auth/login', 'post', 422);

        $token = (string) $login->json('data.token.access_token');
        $this->app['auth']->forgetGuards();
        $this->assertDocumented($this->withToken($token)->getJson('/api/v1/auth/me'), '/auth/me', 'get', 200);
        $this->app['auth']->forgetGuards();
        $this->assertDocumented($this->withToken($token)->postJson('/api/v1/auth/logout'), '/auth/logout', 'post', 204);
    }

    #[Test]
    public function a_stateful_web_login_returns_no_token_exactly_as_documented(): void
    {
        config(['sanctum.stateful' => ['localhost:8080']]);
        User::factory()->create(['email' => 'admin@example.com', 'password' => 'Correct-Horse-Battery-42']);

        $response = $this->withHeaders(['Origin' => 'http://localhost:8080', 'Referer' => 'http://localhost:8080/'])
            ->postJson('/api/v1/auth/login', ['email' => 'admin@example.com', 'password' => 'Correct-Horse-Battery-42']);

        $this->assertDocumented($response, '/auth/login', 'post', 200);
        $this->assertNull($response->json('data.token'), 'Session mode never returns a token.');
    }

    #[Test]
    public function the_failed_login_limit_is_documented_with_retry_after(): void
    {
        User::factory()->create(['email' => 'admin@example.com', 'password' => 'Correct-Horse-Battery-42']);
        $body = ['email' => 'admin@example.com', 'password' => 'wrong-password-1', 'device_name' => 'pixel-8'];

        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/auth/login', $body)->assertUnauthorized();
        }
        $limited = $this->postJson('/api/v1/auth/login', $body);

        $this->assertDocumented($limited, '/auth/login', 'post', 429);
        $this->assertTrue($limited->headers->has('Retry-After'));
    }

    #[Test]
    public function protected_routes_without_credentials_match_the_documented_401(): void
    {
        $this->assertDocumented($this->getJson('/api/v1/auth/me'), '/auth/me', 'get', 401);
        $this->assertDocumented($this->getJson('/api/v1/employees'), '/employees', 'get', 401);
        $this->assertDocumented($this->deleteJson('/api/v1/departments/1'), '/departments/{department}', 'delete', 401);
    }

    #[Test]
    public function employee_responses_match_the_documentation(): void
    {
        $this->signIn();
        $department = DepartmentModel::factory()->create(['name' => 'Engineering']);
        EmployeeModel::factory()->count(3)->forDepartment($department)->create();

        $list = $this->getJson('/api/v1/employees?search=a&status=active&sort=-joining_date&per_page=2');
        $this->assertDocumented($list, '/employees', 'get', 200);
        $this->assertDocumented($this->getJson('/api/v1/employees?highlighted=true'), '/employees', 'get', 200);
        $this->assertDocumented($this->getJson('/api/v1/employees?sort=salary'), '/employees', 'get', 422);

        $id = EmployeeModel::query()->value('id');
        $this->assertDocumented($this->getJson("/api/v1/employees/{$id}"), '/employees/{employee}', 'get', 200);
        $this->assertDocumented($this->getJson('/api/v1/employees/999999'), '/employees/{employee}', 'get', 404);

        $payload = [
            'employee_code' => 'DOC-0001', 'first_name' => 'Ananya', 'last_name' => 'Rao', 'email' => 'ananya.rao@example.com',
            'phone' => '+91 98450 12345', 'designation' => 'Senior Engineer', 'department_id' => $department->id,
            'joining_date' => '2021-11-30', 'status' => 'active',
        ];
        $created = $this->postJson('/api/v1/employees', $payload);
        $this->assertDocumented($created, '/employees', 'post', 201);
        $this->assertStringStartsWith('/api/v1/employees/', (string) $created->headers->get('Location'));
        $this->assertDocumented($this->postJson('/api/v1/employees', $payload), '/employees', 'post', 422);

        $newId = $created->json('data.id');
        $this->assertDocumented($this->putJson("/api/v1/employees/{$newId}", [...$payload, 'designation' => 'Principal Engineer']), '/employees/{employee}', 'put', 200);
        $this->assertDocumented($this->putJson('/api/v1/employees/999999', [...$payload, 'employee_code' => 'DOC-0002', 'email' => 'someone.else@example.com']), '/employees/{employee}', 'put', 404);
        $this->assertDocumented($this->deleteJson("/api/v1/employees/{$newId}"), '/employees/{employee}', 'delete', 204);
        $this->assertDocumented($this->deleteJson("/api/v1/employees/{$newId}"), '/employees/{employee}', 'delete', 404);
    }

    #[Test]
    public function department_responses_match_the_documentation(): void
    {
        $this->signIn();

        $this->assertDocumented($this->getJson('/api/v1/departments?sort=budget'), '/departments', 'get', 422);
        $created = $this->postJson('/api/v1/departments', ['name' => 'Engineering', 'description' => 'Product engineering and platform teams.']);
        $this->assertDocumented($created, '/departments', 'post', 201);
        $this->assertDocumented($this->postJson('/api/v1/departments', ['name' => 'engineering']), '/departments', 'post', 422);

        $id = $created->json('data.id');
        EmployeeModel::factory()->forDepartment(DepartmentModel::query()->findOrFail($id))->create();

        $this->assertDocumented($this->getJson('/api/v1/departments?search=eng&per_page=10'), '/departments', 'get', 200);
        $this->assertDocumented($this->getJson("/api/v1/departments/{$id}"), '/departments/{department}', 'get', 200);
        $this->assertDocumented($this->getJson('/api/v1/departments/999999'), '/departments/{department}', 'get', 404);
        $this->assertDocumented($this->putJson("/api/v1/departments/{$id}", ['name' => 'Platform Engineering', 'description' => null]), '/departments/{department}', 'put', 200);
        $this->assertDocumented($this->deleteJson("/api/v1/departments/{$id}"), '/departments/{department}', 'delete', 409);

        $empty = DepartmentModel::factory()->create();
        $this->assertDocumented($this->deleteJson("/api/v1/departments/{$empty->id}"), '/departments/{department}', 'delete', 204);
    }

    #[Test]
    public function the_dashboard_summary_matches_the_documentation(): void
    {
        $this->assertDocumented($this->getJson('/api/v1/dashboard/summary'), '/dashboard/summary', 'get', 401);

        $this->signIn();
        $department = DepartmentModel::factory()->create();
        EmployeeModel::factory()->count(7)->forDepartment($department)->create();

        $response = $this->getJson('/api/v1/dashboard/summary');
        $this->assertDocumented($response, '/dashboard/summary', 'get', 200);
        $this->assertCount(5, $response->json('data.recent_employees'));
    }

    #[Test]
    public function the_validator_rejects_an_undocumented_property_so_drift_is_caught(): void
    {
        $schema = $this->spec->resolve('#/components/schemas/User');

        $this->assertSame([], $this->spec->validate(['id' => 1, 'name' => 'A', 'email' => 'a@example.com'], $schema));
        $this->assertNotSame([], $this->spec->validate(['id' => 1, 'name' => 'A', 'email' => 'a@example.com', 'password' => 'x'], $schema));
        $this->assertNotSame([], $this->spec->validate(['id' => '1', 'name' => 'A', 'email' => 'a@example.com'], $schema));
    }
}
