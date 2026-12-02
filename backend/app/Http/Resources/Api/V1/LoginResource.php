<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Application\Auth\DTOs\LoginResult;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Token mode: {user, token}. Session mode: {user} with no `token` key at all (§4.1).
 *
 * @property LoginResult $resource
 */
final class LoginResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $body = ['user' => (new UserResource($this->resource->user))->toArray($request)];

        if ($this->resource->token !== null) {
            $body['token'] = [
                'type' => 'Bearer',
                'access_token' => $this->resource->token->plainTextToken,
                'expires_at' => $this->resource->token->expiresAt->format('Y-m-d\TH:i:s\Z'),
            ];
        }

        return $body;
    }
}
