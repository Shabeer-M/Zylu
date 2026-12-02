<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Application\Auth\UseCases\GetCurrentUser;
use App\Application\Auth\UseCases\Login;
use App\Application\Auth\UseCases\Logout;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Resources\Api\V1\LoginResource;
use App\Http\Resources\Api\V1\UserResource;
use Illuminate\Http\Response;

/** API_SPECIFICATION §4. */
final class AuthController extends Controller
{
    public function login(LoginRequest $request, Login $login): LoginResource
    {
        return new LoginResource($login->execute($request->credentials(), $request->mode(), $request->deviceName()));
    }

    public function logout(Logout $logout): Response
    {
        $logout->execute();

        return response()->noContent();
    }

    public function me(GetCurrentUser $currentUser): UserResource
    {
        return new UserResource($currentUser->execute());
    }
}
