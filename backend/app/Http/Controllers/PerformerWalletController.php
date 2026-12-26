<?php

namespace App\Http\Controllers;

use App\Models\PerformerWithdrawalRequest;
use App\Models\WalletTransaction;
use App\Services\PerformerWallet;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;

class PerformerWalletController extends Controller
{
    use ApiResponse;

    private const QUOTE = ['provider_id' => 'required|uuid', 'amount' => 'required|integer|min:10000|max:9999999999999'];

    public function index(Request $request)
    {
        $user = $request->user('api');
        abort_unless(PerformerWallet::supports($user), 403);
        $input = $request->validate(['page' => 'integer|min:1|max:100000', 'view' => 'in:all,income,requests']);
        $view = $input['view'] ?? 'all';
        $transactions = WalletTransaction::where('user_id', $user->id);
        $income = (clone $transactions)->where('status', 'completed')->where('type', 'escrow_release');
        $requests = PerformerWithdrawalRequest::where('user_id', $user->id);
        $pending = (clone $requests)->where('status', 'pending')->first();
        $history = match ($view) {
            'requests' => $requests,
            'income' => $income,
            default => $transactions,
        };
        $columns = $view === 'requests' ? ['id', 'provider', 'last_four', 'amount', 'fee', 'status', 'created_at']
            : ['id', 'type', 'amount', 'fee', 'reference_number', 'status', 'created_at'];
        if ($view === 'income') {
            $columns[] = 'description';
        }
        return $this->successResponse('Dompet', [
            'balance' => $user->balance,
            'has_pin' => !empty($user->wallet_pin),
            'income' => (clone $income)->sum('amount'),
            'month' => (clone $income)->whereBetween('created_at', [now()->startOfMonth(), now()])->sum('amount'),
            'pending' => $pending,
            'history' => $history->latest()->orderByDesc('id')->paginate(8, $columns, 'page', $input['page'] ?? 1),
        ]);
    }

    public function quote(Request $request)
    {
        return $this->successResponse('Estimasi', PerformerWallet::quote($request->user('api'), $request->validate(self::QUOTE)));
    }

    public function store(Request $request)
    {
        $data = $request->validate(self::QUOTE + [
            'pin' => ['required', 'string', 'regex:/^[0-9]{4,8}$/D'],
            'request_key' => 'required|uuid',
            'provider' => 'required|string|max:100',
            'account_number' => ['required', 'string', 'regex:/^[0-9]{6,30}$/D'],
            'fee' => 'required|numeric|min:0',
        ]);
        $entry = PerformerWallet::enqueue($request->user('api'), $data);
        return $this->successResponse('Permintaan tercatat.', $entry, 201);
    }

    public function cancel(Request $request, string $id)
    {
        $user = $request->user('api');
        abort_unless(PerformerWallet::supports($user), 403);
        $changed = PerformerWithdrawalRequest::where('user_id', $user->id)->whereKey($id)
            ->where('status', 'pending')->update(['status' => 'cancelled']);
        abort_unless($changed, 409);
        return $this->successResponse('Permintaan dibatalkan.');
    }
}
