<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\V1;

use App\Application\Auth\DTOs\AuthMode;
use App\Application\Auth\DTOs\Credentials;
use Illuminate\Foundation\Http\FormRequest;

/**
 * POST /api/v1/auth/login (API_SPECIFICATION §4.1).
 *
 * The mode comes only from whether the request is stateful: Sanctum starts a session solely for
 * configured first-party origins. Session mode ignores device_name; token mode requires it.
 */
final class LoginRequest extends FormRequest
{
    /**
     * @return array<string, list<string>>
     */
    public function rules(): array
    {
        $rules = [
            'email' => ['required', 'string', 'email', 'max:255'],
            'password' => ['required', 'string', 'max:255'],
        ];

        if ($this->mode() === AuthMode::Token) {
            $rules['device_name'] = ['required', 'string', 'max:100'];
        }

        return $rules;
    }

    public function mode(): AuthMode
    {
        return $this->hasSession() ? AuthMode::Session : AuthMode::Token;
    }

    public function credentials(): Credentials
    {
        return new Credentials(
            $this->string('email')->toString(),
            $this->string('password')->toString(),
            (string) $this->ip(),
        );
    }

    public function deviceName(): ?string
    {
        return $this->mode() === AuthMode::Token ? $this->string('device_name')->toString() : null;
    }
}
