
using Microsoft.EntityFrameworkCore;
using FitCheck.Infrastructure.Data;

namespace FitCheck.Infrastructure.Data.Seeders;

public static class DatabaseSeeder
{
    public static async Task SeedAsync(
        ApplicationDbContext db,
        bool isDevelopment)
    {
        // Wszystkie seedery wykonujemy w jednej transakcji.
        await using var transaction =
            await db.Database.BeginTransactionAsync();

        try
        {
            // Krok 1: słownik typów pomiarów.
            await MeasurementTypeSeeder.SeedAsync(db);

            // Krok 2: przykładowi użytkownicy, ubrania i pomiary.
            // Tylko w środowisku Development.
            if (isDevelopment)
            {
                await DevelopmentDataSeeder.SeedAsync(db);
            }

            await transaction.CommitAsync();
        }
        catch
        {
            await transaction.RollbackAsync();
            throw;
        }
    }
}
