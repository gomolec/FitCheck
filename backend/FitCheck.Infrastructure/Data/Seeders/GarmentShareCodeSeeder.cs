using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Infrastructure.Data.Seeders;

internal static class GarmentShareCodeSeeder
{
    public static async Task SeedAsync(ApplicationDbContext db, List<Garment> garments)
    {
        var codes = new Dictionary<Guid, string>
        {
            [new Guid("aaaaaaaa-0000-0000-0000-000000000003")] = "TEST0001",
            [new Guid("bbbbbbbb-0000-0000-0000-000000000003")] = "TEST0002",
            [new Guid("cccccccc-0000-0000-0000-000000000003")] = "TEST0003",
            [new Guid("dddddddd-0000-0000-0000-000000000003")] = "TEST0004",
        };
        foreach (var garment in garments)
        {
            if (!codes.TryGetValue(garment.Id, out var code))
                continue;

            if (await db.GarmentShareCodes.AnyAsync(c => c.Code == code || c.GarmentId == garment.Id))
                continue;

            db.GarmentShareCodes.Add(new GarmentShareCode { GarmentId = garment.Id, Code = code });
        }
    }
}
