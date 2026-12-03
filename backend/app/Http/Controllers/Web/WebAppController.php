<?php

declare(strict_types=1);

namespace App\Http\Controllers\Web;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\Mime\MimeTypes;

/**
 * Serves a Flutter web build from the same origin as the API (config/web_app.php). The route only
 * matches GET/HEAD paths outside /api and /sanctum, which are never answered with the app shell.
 *
 * Safety rules, all covered by tests/Feature/Web/WebAppTest.php:
 *  - any path segment that starts with a dot (.env, .git, .htaccess, ...) is a 404, never the shell;
 *  - only real files inside the build directory are served; traversal and symlinks that resolve
 *    outside it are a 404;
 *  - every other GET is the app shell (deep links).
 *
 * Cache policy (a new release must never leave users on stale application code):
 *  - the entry points that decide which code runs (index.html, flutter_bootstrap.js,
 *    flutter_service_worker.js, version.json, manifest.json) are `no-cache`: stored, but
 *    revalidated on every use;
 *  - files whose name carries a content hash (name.<8+ hex>.ext) never change, so they are
 *    cached for a year and marked immutable;
 *  - everything else (main.dart.js, canvaskit, assets: Flutter does not hash these names) is also
 *    revalidated, which costs a cheap 304 when nothing changed.
 */
final class WebAppController extends Controller
{
    /** Entry points: revalidated on every use. */
    private const ENTRY_POINTS = ['index.html', 'flutter_bootstrap.js', 'flutter_service_worker.js', 'version.json', 'manifest.json'];

    public function __invoke(Request $request): Response
    {
        $root = config('web_app.path');
        $root = is_string($root) && $root !== '' ? realpath($root) : false;
        $path = trim($request->decodedPath(), '/');

        if ($root === false || $this->isReserved($path) || $this->hasHiddenSegment($path)) {
            abort(404);
        }

        if ($path !== '') {
            $candidate = $root.DIRECTORY_SEPARATOR.$path;
            if (file_exists($candidate) || is_link($candidate)) {
                $resolved = realpath($candidate);
                // Something exists at this path. It must be a regular file inside the build directory;
                // a symlink (or anything else) pointing outside it is refused, not papered over.
                if ($resolved === false || ! str_starts_with($resolved, $root.DIRECTORY_SEPARATOR)) {
                    abort(404);
                }
                if (is_file($resolved)) {
                    return $this->respond($request, $resolved, $path);
                }
            }
        }

        $index = $root.DIRECTORY_SEPARATOR.'index.html';
        if (! is_file($index)) {
            abort(404);
        }

        return $this->respond($request, $index, 'index.html');
    }

    private function isReserved(string $path): bool
    {
        return $path === 'api' || str_starts_with($path, 'api/') || $path === 'sanctum' || str_starts_with($path, 'sanctum/');
    }

    private function hasHiddenSegment(string $path): bool
    {
        foreach (explode('/', $path) as $segment) {
            if ($segment !== '' && str_starts_with($segment, '.')) {
                return true;
            }
        }

        return false;
    }

    private function respond(Request $request, string $file, string $relative): Response
    {
        $extension = strtolower(pathinfo($file, PATHINFO_EXTENSION));
        $type = match ($extension) {
            'html' => 'text/html; charset=UTF-8',
            'js', 'mjs' => 'application/javascript',
            'wasm' => 'application/wasm',
            'json' => 'application/json',
            default => MimeTypes::getDefault()->getMimeTypes($extension)[0] ?? 'application/octet-stream',
        };

        $response = new BinaryFileResponse($file, 200, ['Content-Type' => $type]);
        $response->setAutoEtag();

        if (in_array($relative, self::ENTRY_POINTS, true) || $relative === 'index.html') {
            $response->headers->set('Cache-Control', 'no-cache');
        } elseif (preg_match('/[.\-][0-9a-f]{8,}\.[A-Za-z0-9]+$/', basename($relative)) === 1) {
            $response->headers->set('Cache-Control', 'public, max-age=31536000, immutable');
        } else {
            $response->headers->set('Cache-Control', 'no-cache');
        }

        // 304 when the browser's copy is current (ETag / Last-Modified).
        $response->isNotModified($request);

        return $response;
    }
}
