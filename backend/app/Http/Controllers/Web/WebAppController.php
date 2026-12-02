<?php

declare(strict_types=1);

namespace App\Http\Controllers\Web;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\Mime\MimeTypes;

/**
 * Serves a Flutter web build from the same origin as the API (config/web_app.php). The route only
 * matches GET/HEAD paths outside /api and /sanctum, which are never answered with the app shell.
 */
final class WebAppController extends Controller
{
    public function __invoke(Request $request): BinaryFileResponse
    {
        $root = config('web_app.path');
        $root = is_string($root) && $root !== '' ? realpath($root) : false;
        $path = trim($request->path(), '/');

        if ($root === false || $path === 'api' || str_starts_with($path, 'api/') || $path === 'sanctum' || str_starts_with($path, 'sanctum/')) {
            abort(404);
        }

        $file = $path === '' ? false : realpath($root.DIRECTORY_SEPARATOR.$path);
        // Only real files inside the build directory; anything else (including ../ tricks) is the app shell.
        $isAsset = $file !== false && is_file($file) && str_starts_with($file, $root.DIRECTORY_SEPARATOR);

        if (! $isAsset) {
            $file = $root.DIRECTORY_SEPARATOR.'index.html';
            if (! is_file($file)) {
                abort(404);
            }

            // The shell must never be cached, or a new deployment would not reach returning users.
            $shell = new BinaryFileResponse($file, 200, ['Content-Type' => 'text/html; charset=UTF-8']);
            $shell->headers->set('Cache-Control', 'no-cache, must-revalidate, max-age=0');

            return $shell;
        }

        $extension = strtolower(pathinfo($file, PATHINFO_EXTENSION));
        $type = match ($extension) {
            'js', 'mjs' => 'application/javascript',
            'wasm' => 'application/wasm',
            'json' => 'application/json',
            default => MimeTypes::getDefault()->getMimeTypes($extension)[0] ?? 'application/octet-stream',
        };

        return (new BinaryFileResponse($file, 200, ['Content-Type' => $type]))->setPublic()->setMaxAge(3600);
    }
}
