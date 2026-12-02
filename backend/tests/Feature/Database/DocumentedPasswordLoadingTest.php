<?php

namespace Tests\Feature\Database;

use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use RuntimeException;
use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * Second PR #3 review, Finding 3: the documented way to export DB_PASSWORD for database tests and
 * the testing reset must yield exactly the value Laravel's dotenv parser reads from backend/.env:
 * surrounding quotes removed, escapes resolved, inner/outer spaces, quotes, `#` and `$` kept,
 * inline comments dropped. The command is taken verbatim from the docs and run in bash against a
 * fixture `.env` holding a FAKE password, so no real secret is ever involved.
 */
class DocumentedPasswordLoadingTest extends TestCase
{
    private const FIXTURE_ENV = <<<'ENV'
        APP_NAME=Fixture
        DB_PASSWORD=" lead 'sq' \"dq\" #hash $dollar back\\slash trail "   # inline comment
        ENV;

    private const EXPECTED_PASSWORD = " lead 'sq' \"dq\" #hash \$dollar back\\slash trail ";

    /**
     * @return array<string, array{0: string}>
     */
    public static function documents(): array
    {
        return [
            'README.md' => ['README.md'],
            'docs/DATABASE_DESIGN.md' => ['docs/DATABASE_DESIGN.md'],
        ];
    }

    #[Test]
    #[DataProvider('documents')]
    public function the_documented_command_exports_the_exact_dotenv_password(string $document): void
    {
        $command = $this->documentedCommand($document);
        $directory = $this->fixtureDirectory();

        try {
            $process = Process::fromShellCommandline(
                $command.'; printf "%s" "$DB_PASSWORD"',
                $directory,
                ['DB_PASSWORD' => false],
                timeout: 60,
            );
            $process->run();

            $this->assertSame(0, $process->getExitCode(), $process->getErrorOutput());
            $this->assertSame(self::EXPECTED_PASSWORD, $process->getOutput(), "{$document}: the exported value must equal the dotenv value.");
            $this->assertSame('', $process->getErrorOutput(), 'Nothing is written to the terminal.');
        } finally {
            @unlink($directory.'/.env');
            @unlink($directory.'/vendor');
            @rmdir($directory);
        }
    }

    private function documentedCommand(string $document): string
    {
        $contents = (string) file_get_contents(dirname(base_path()).'/'.$document);

        if (preg_match('/export DB_PASSWORD="\$\(.+?\)"/', $contents, $matches) !== 1) {
            $this->fail("{$document} documents no `export DB_PASSWORD=\"\$(...)\"` command.");
        }

        return $matches[0];
    }

    private function fixtureDirectory(): string
    {
        $directory = sys_get_temp_dir().'/zylu-password-doc-'.bin2hex(random_bytes(6));

        if (! mkdir($directory) || ! symlink(base_path('vendor'), $directory.'/vendor')) {
            throw new RuntimeException('Could not create the fixture directory.');
        }
        file_put_contents($directory.'/.env', self::FIXTURE_ENV."\n");

        return $directory;
    }
}
