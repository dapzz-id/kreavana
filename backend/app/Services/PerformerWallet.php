<?php

namespace App\Services;

use App\Enums\RoleType;
use App\Models\PaymentProvider;
use App\Models\PerformerWithdrawalRequest;
use App\Models\User;
use App\Models\WalletFee;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

final class PerformerWallet
{
    public static function supports(User $user): bool
    {
        if ($user->role !== RoleType::Creator) {
            return false;
        }
        $slug = strtolower(str_replace([' ', '-'], '_', trim((string) $user->sub_role)));
        return in_array($slug, [
            'mc', 'singer', 'penyanyi', 'musician', 'musisi', 'tukang_kendang', 'talent',
            'performer', 'talent_performer', 'model', 'talent_model', 'actor', 'aktor',
            'dancer', 'penari', 'voice_over', 'voiceover', 'vo',
        ], true);
    }

    public static function quote(User $user, array $data): array
    {
        abort_unless(self::supports($user), 403);
        $provider = PaymentProvider::active()->whereIn('type', ['bank', 'ewallet'])->findOrFail($data['provider_id']);
        $rule = WalletFee::active()->where('transaction_type', 'withdraw')
            ->where(fn ($q) => $q->whereNull('payment_provider_code')->orWhere('payment_provider_code', $provider->code))
            ->orderByRaw('payment_provider_code IS NOT NULL DESC')->latest('effective_from')->first();
        abort_unless($rule, 503);
        $amount = (int) $data['amount'];
        $fee = $rule->calculateFee($amount);
        abort_if($amount > $user->balance || $amount < $rule->min_transaction_amount
            || ($rule->max_transaction_amount !== null && $amount > $rule->max_transaction_amount)
            || $fee['net_amount'] <= 0 || $fee['fee_total'] < 0, 422);
        return ['provider' => $provider->name, 'fee' => $fee['fee_total'], 'net' => $fee['net_amount']];
    }

    public static function enqueue(User $actor, array $data): PerformerWithdrawalRequest
    {
        return DB::transaction(function () use ($actor, $data) {
            $user = User::lockForUpdate()->findOrFail($actor->id);
            abort_unless(self::supports($user), 403);
            abort_unless($user->wallet_pin && Hash::check($data['pin'], $user->wallet_pin), 403);
            $mine = PerformerWithdrawalRequest::where('user_id', $user->id);
            abort_if($mine->where(fn ($q) => $q->where('status', 'pending')
                ->orWhere('request_key', $data['request_key']))->exists(), 409);
            $quote = self::quote($user, $data);
            abort_if((float) $data['fee'] !== $quote['fee'] || $data['provider'] !== $quote['provider'], 409);

            // No debit, reservation or transfer occurs at submission.
            $entry = new PerformerWithdrawalRequest();
            $entry->user_id = $user->id;
            $entry->request_key = $data['request_key'];
            $entry->provider = $quote['provider'];
            $entry->account_number = $data['account_number'];
            $entry->last_four = substr($data['account_number'], -4);
            $entry->amount = $data['amount'];
            $entry->fee = $quote['fee'];
            $entry->status = 'pending';
            $entry->save();
            return $entry;
        });
    }
}
