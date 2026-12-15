using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Infrastructure.Data.Seeders;

public static class DevelopmentDataSeeder
{
    public static async Task SeedAsync(ApplicationDbContext db)
    {
        await UserSeeder.SeedAsync(db);
        var categories = await CategorySeeder.SeedAsync(db);
        await db.SaveChangesAsync();

        var garments = await GarmentSeeder.SeedAsync(db, categories);
        await WardrobeSeeder.SeedAsync(db, garments);
        await GarmentShareCodeSeeder.SeedAsync(db, garments);
        await db.SaveChangesAsync();
    }
}
