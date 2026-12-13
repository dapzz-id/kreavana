<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        $this->call([
            UserSeeder::class,
            PaymentProviderSeeder::class,
            WalletFeeSeeder::class,
            CreatorPortfolioSeeder::class,
            CreatorServiceSeeder::class,
            CreatorScheduleSeeder::class,
            JobContractSeeder::class,
            MarketplaceSeeder::class,
            ChatSeeder::class,
            RemainingTablesSeeder::class,
            OpportunityLocationSeeder::class,
            DashboardMockSeeder::class,
            ReviewSeeder::class,
            CreatorReviewsSeeder::class,
            InstitutionResourceSeeder::class,
            CollaborationSeeder::class,
            CorporateDummySeeder::class,
            PresentationDemoSeeder::class,
            SchoolDummySeeder::class,
            VideographerDemoSeeder::class,
        ]);
    }
}
