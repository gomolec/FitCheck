
using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;
using FitCheck.Infrastructure.Data;

namespace FitCheck.Infrastructure.Data.Seeders;

public static class MeasurementTypeSeeder
{
    public static async Task SeedAsync(ApplicationDbContext db)
    {
        var measurementTypes = new[]
        {
            new MeasurementType
            {
                Id = Guid.Parse("11111111-1111-1111-1111-111111111111"),
                Name = "WaistWidth"
            },
            new MeasurementType
            {
                Id = Guid.Parse("22222222-2222-2222-2222-222222222222"),
                Name = "LegLength"
            },
            new MeasurementType
            {
                Id = Guid.Parse("33333333-3333-3333-3333-333333333333"),
                Name = "ChestWidth"
            },
            new MeasurementType
            {
                Id = Guid.Parse("44444444-4444-4444-4444-444444444444"),
                Name = "SleeveLength"
            },
            new MeasurementType
            {
                Id = Guid.Parse("55555555-5555-5555-5555-555555555555"),
                Name = "HipWidth"
            }
        };

        foreach (var type in measurementTypes)
        {
            bool exists = await db.MeasurementTypes
                .AnyAsync(x => x.Name == type.Name);

            if (!exists)
            {
                db.MeasurementTypes.Add(type);
            }
        }

        await db.SaveChangesAsync();
    }
}
