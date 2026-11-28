
using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;
using FitCheck.Infrastructure.Data;

namespace FitCheck.Infrastructure.Data.Seeders;

public static class DevelopmentDataSeeder
{
    public static async Task SeedAsync(ApplicationDbContext db)
    {
        // 1. Użytkownicy

        var user1 = await db.Users
            .FirstOrDefaultAsync(x => x.Email == "test@fitcheck.com");

        if (user1 == null)
        {
            user1 = new User
            {
                Id = Guid.Parse("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"),
                Email = "test@fitcheck.com",
                Username = "TestUser",
                PasswordHash = BCrypt.Net.BCrypt.HashPassword("FitCheck123!"),
                Role = "User",
                CreatedAt = DateTime.UtcNow
            };

            db.Users.Add(user1);
        }

        var user2 = await db.Users
            .FirstOrDefaultAsync(x => x.Email == "anna@fitcheck.com");

        if (user2 == null)
        {
            user2 = new User
            {
                Id = Guid.Parse("bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"),
                Email = "anna@fitcheck.com",
                Username = "Anna",
                PasswordHash = BCrypt.Net.BCrypt.HashPassword("FitCheck123!"),
                Role = "User",
                CreatedAt = DateTime.UtcNow
            };

            db.Users.Add(user2);
        }

        await db.SaveChangesAsync();

        // 2. Pobranie typów pomiarów

        var waist = await db.MeasurementTypes
            .FirstAsync(x => x.Name == "WaistWidth");

        var legLength = await db.MeasurementTypes
            .FirstAsync(x => x.Name == "LegLength");

        var chest = await db.MeasurementTypes
            .FirstAsync(x => x.Name == "ChestWidth");

        var sleeve = await db.MeasurementTypes
            .FirstAsync(x => x.Name == "SleeveLength");

        var hips = await db.MeasurementTypes
            .FirstAsync(x => x.Name == "HipWidth");

        // 3. Ubrania użytkownika TestUser

        var jeans = await db.Garments.FindAsync(
            Guid.Parse("aaaaaaaa-0000-0000-0000-000000000001"));

        if (jeans == null)
        {
            jeans = new Garment
            {
                Id = Guid.Parse("aaaaaaaa-0000-0000-0000-000000000001"),
                UserId = user1.Id,
                Name = "Jeans",
                SizeLabel = "M",
                ImageUrl = null,
                CreatedAt = DateTime.UtcNow
            };

            jeans.Measurements = new List<GarmentMeasurement>
            {
                new()
                {
                    MeasurementTypeId = waist.Id,
                    ValueCm = 40
                },
                new()
                {
                    MeasurementTypeId = legLength.Id,
                    ValueCm = 102
                },
                new()
                {
                    MeasurementTypeId = hips.Id,
                    ValueCm = 48
                }
            };

            db.Garments.Add(jeans);
        }

        var hoodie = await db.Garments.FindAsync(
            Guid.Parse("aaaaaaaa-0000-0000-0000-000000000002"));

        if (hoodie == null)
        {
            hoodie = new Garment
            {
                Id = Guid.Parse("aaaaaaaa-0000-0000-0000-000000000002"),
                UserId = user1.Id,
                Name = "Hoodie",
                SizeLabel = "L",
                ImageUrl = null,
                CreatedAt = DateTime.UtcNow
            };

            hoodie.Measurements = new List<GarmentMeasurement>
            {
                new()
                {
                    MeasurementTypeId = chest.Id,
                    ValueCm = 58
                },
                new()
                {
                    MeasurementTypeId = sleeve.Id,
                    ValueCm = 64
                },
                new()
                {
                    MeasurementTypeId = waist.Id,
                    ValueCm = 55
                }
            };

            db.Garments.Add(hoodie);
        }

        // 4. Ubrania użytkownika Anna

        var tshirt = await db.Garments.FindAsync(
            Guid.Parse("bbbbbbbb-0000-0000-0000-000000000001"));

        if (tshirt == null)
        {
            tshirt = new Garment
            {
                Id = Guid.Parse("bbbbbbbb-0000-0000-0000-000000000001"),
                UserId = user2.Id,
                Name = "T-shirt",
                SizeLabel = "S",
                ImageUrl = null,
                CreatedAt = DateTime.UtcNow
            };

            tshirt.Measurements = new List<GarmentMeasurement>
            {
                new()
                {
                    MeasurementTypeId = chest.Id,
                    ValueCm = 46
                },
                new()
                {
                    MeasurementTypeId = waist.Id,
                    ValueCm = 44
                },
                new()
                {
                    MeasurementTypeId = sleeve.Id,
                    ValueCm = 19
                }
            };

            db.Garments.Add(tshirt);
        }

        var trousers = await db.Garments.FindAsync(
            Guid.Parse("bbbbbbbb-0000-0000-0000-000000000002"));

        if (trousers == null)
        {
            trousers = new Garment
            {
                Id = Guid.Parse("bbbbbbbb-0000-0000-0000-000000000002"),
                UserId = user2.Id,
                Name = "Trousers",
                SizeLabel = "S",
                ImageUrl = null,
                CreatedAt = DateTime.UtcNow
            };

            trousers.Measurements = new List<GarmentMeasurement>
            {
                new()
                {
                    MeasurementTypeId = waist.Id,
                    ValueCm = 36
                },
                new()
                {
                    MeasurementTypeId = legLength.Id,
                    ValueCm = 98
                },
                new()
                {
                    MeasurementTypeId = hips.Id,
                    ValueCm = 45
                }
            };

            db.Garments.Add(trousers);
        }

        await db.SaveChangesAsync();
    }
}
