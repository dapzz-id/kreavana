<?php

namespace Tests\Feature;

use App\Http\Controllers\PerformerWalletController;
use App\Models\PerformerWithdrawalRequest;
use App\Models\User;
use App\Models\WalletTransaction;
use App\Services\PerformerWallet;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;
use Symfony\Component\HttpKernel\Exception\HttpException;
use Tests\TestCase;

class PerformerWalletTest extends TestCase
{
    private User $user;
    private array $input;

    protected function setUp(): void
    {
        parent::setUp();
        config(['database.default' => 'wallet_test', 'database.connections.wallet_test' => [
            'driver' => 'sqlite', 'database' => ':memory:', 'foreign_key_constraints' => true,
        ], 'app.key' => 'base64:'.base64_encode(random_bytes(32))]);
        Schema::create('users', function (Blueprint $t) {
            $t->uuid('id')->primary();
            $t->string('role');
            $t->string('sub_role');
            $t->string('wallet_pin');
            $t->decimal('balance', 15, 2)->default(0);
            $t->timestamps();
        });
        foreach (['2026_09_26_000001_create_payment_providers_table', '2026_09_26_000004_create_wallet_fees_table',
            '2026_01_01_000017_create_wallet_transactions_table', '2026_12_26_213955_create_performer_withdrawal_requests_table'] as $name) {
            (require database_path("migrations/$name.php"))->up();
        }
        Schema::table('wallet_transactions', fn (Blueprint $t) => $t->string('ledger_hash')->nullable());
        $id = (string) Str::uuid();
        $provider = (string) Str::uuid();
        $pin = (string) random_int(100000, 999999);
        DB::table('users')->insert(['id' => $id, 'role' => 'creator', 'sub_role' => 'mc', 'wallet_pin' => Hash::make($pin)]);
        $tx = WalletTransaction::create(['user_id' => $id, 'type' => 'escrow_release', 'amount' => 50000,
            'status' => 'completed', 'payment_method' => 'wallet', 'reference_number' => Str::uuid()->toString()]);
        $tx->ledger_hash = $tx->generateLedgerHash();
        $tx->save();
        DB::table('users')->where('id', $id)->update(['balance' => $tx->amount]);
        $this->user = User::findOrFail($id);
        DB::table('payment_providers')->insert(['id' => $provider, 'type' => 'bank', 'code' => 'TEST', 'name' => 'Bank']);
        DB::table('wallet_fees')->insert(['id' => Str::uuid()->toString(), 'transaction_type' => 'withdraw', 'fee_percent' => 5]);
        $this->input = ['amount' => 20000, 'pin' => $pin, 'provider_id' => $provider, 'provider' => 'Bank',
            'account_number' => '0012345678', 'fee' => 1000, 'request_key' => Str::uuid()->toString()];
    }

    private function request(): Request
    {
        return Request::create('/', 'POST', $this->input)->setUserResolver(fn () => $this->user);
    }

    public function test_queue_is_private_idempotent_and_never_debits(): void
    {
        $controller = new PerformerWalletController();
        $response = $controller->store($this->request());
        $this->assertSame(201, $response->status());
        $row = PerformerWithdrawalRequest::firstOrFail();
        $this->assertSame('pending', $row->status);
        $this->assertSame('5678', $row->last_four);
        $this->assertNotSame($this->input['account_number'], $row->getRawOriginal('account_number'));
        $this->assertStringNotContainsString($this->input['account_number'], $response->getContent());
        $summary = $controller->index($this->request())->getData(true)['data'];
        $this->assertEquals(50000, $summary['income']);
        $this->assertStringNotContainsString('ledger_hash', json_encode($summary));
        $this->assertEquals(50000, $this->user->fresh()->balance);
        $this->assertSame(1, WalletTransaction::count());
        $this->denied(['request_key' => Str::uuid()->toString()], 409);
        $controller->cancel($this->request(), $row->id);
        $this->assertSame('cancelled', $row->fresh()->status);
        $this->denied([], 409);
    }

    private function denied(array $changes, int $code): void
    {
        try {
            PerformerWallet::enqueue($this->user, $changes + $this->input);
            $this->fail('Unexpected approval');
        } catch (HttpException $e) {
            $this->assertSame($code, $e->getStatusCode());
        }
    }

    public function test_pin_limits_and_role(): void
    {
        $this->denied(['pin' => '000000'], 403);
        $this->denied(['fee' => 0], 409);
        $this->denied(['amount' => 60000], 422);
        foreach (['mc', 'singer', 'musician', 'tukang_kendang', 'talent', 'model', 'aktor', 'penari', 'voice_over'] as $slug) {
            $this->user->sub_role = $slug;
            $this->assertTrue(PerformerWallet::supports($this->user));
        }
        $this->user->sub_role = 'editor';
        $this->user->save();
        $this->denied([], 403);
        $this->assertSame(0, PerformerWithdrawalRequest::count());
    }

    public function test_other_users_cannot_view_or_cancel_the_request(): void
    {
        $controller = new PerformerWalletController();
        $entry = PerformerWallet::enqueue($this->user, $this->input);
        $this->user->id = Str::uuid()->toString();
        $summary = $controller->index($this->request())->getData(true)['data'];
        $this->assertNull($summary['pending']);
        $this->assertSame(0, $summary['history']['total']);
        $this->assertEquals(0, $summary['income']);
        try {
            $controller->cancel($this->request(), $entry->id);
            $this->fail('Cross-account cancellation');
        } catch (HttpException $e) {
            $this->assertSame(409, $e->getStatusCode());
        }
        $this->assertSame('pending', $entry->fresh()->status);
    }

    public function test_legacy_withdraw_is_blocked_and_reset_requires_existing_pin(): void
    {
        $controller = app(\App\Http\Controllers\WalletController::class);
        auth('api')->setUser($this->user);
        $this->assertSame(409, $controller->withdraw(new \App\Http\Requests\WithdrawRequest())->status());
        try {
            $controller->resetPin(Request::create('/', 'POST', ['pin' => $this->input['pin'], 'current_pin' => '000000']));
            $this->fail('Reset without matching PIN');
        } catch (HttpException $e) {
            $this->assertSame(403, $e->getStatusCode());
        }
        $this->assertEquals(50000, $this->user->fresh()->balance);
    }

    public function test_migration_is_reversible(): void
    {
        (require database_path('migrations/2026_12_26_213955_create_performer_withdrawal_requests_table.php'))->down();
        $this->assertFalse(Schema::hasTable('performer_withdrawal_requests'));
    }
}
