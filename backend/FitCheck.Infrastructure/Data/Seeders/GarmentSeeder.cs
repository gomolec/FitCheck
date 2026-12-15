using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Infrastructure.Data.Seeders;

internal static class GarmentSeeder
{
    public static async Task<List<Garment>> SeedAsync(ApplicationDbContext db, Dictionary<string, Guid> categories)
    {
        var types = await db.MeasurementTypes.ToDictionaryAsync(t => t.Name, t => t.Id);
        var garments = new List<Garment>();
        var owners = await db.Users.Select(u => u.Id).ToListAsync();

        await AddAsync("aaaaaaaa-0000-0000-0000-000000000001", UserSeeder.Test,
            "Jeans", "M", "Spodnie", Bottom(40, 102, 48));
        await AddAsync("aaaaaaaa-0000-0000-0000-000000000002", UserSeeder.Test,
            "Hoodie", "L", "Bluzy", Top(58, 64, 55));
        await AddAsync("aaaaaaaa-0000-0000-0000-000000000003", UserSeeder.Test,
            "Koszula w kratę", "M", "Koszule", Top(54, 62, 51));
        await AddAsync("aaaaaaaa-0000-0000-0000-000000000004", UserSeeder.Test,
            "Kurtka jeansowa", "L", "Kurtki", Top(59, 65, 56));

        await AddAsync("bbbbbbbb-0000-0000-0000-000000000001", UserSeeder.Anna,
            "T-shirt", "S", "Koszulki", Top(46, 19, 44));
        await AddAsync("bbbbbbbb-0000-0000-0000-000000000002", UserSeeder.Anna,
            "Trousers", "S", "Spodnie", Bottom(36, 98, 45));
        await AddAsync("bbbbbbbb-0000-0000-0000-000000000003", UserSeeder.Anna,
            "Sweter w paski", "M", "Swetry", Top(52, 59, 48));
        await AddAsync("bbbbbbbb-0000-0000-0000-000000000004", UserSeeder.Anna,
            "Bluza z kapturem", "M", "Bluzy", Top(54, 60, 50));

        await AddAsync("cccccccc-0000-0000-0000-000000000001", UserSeeder.Kuba,
            "Chinosy", "L", "Spodnie", Bottom(44, 106, 52));
        await AddAsync("cccccccc-0000-0000-0000-000000000002", UserSeeder.Kuba,
            "Koszulka sportowa", "L", "Koszulki", Top(56, 22, 53));
        await AddAsync("cccccccc-0000-0000-0000-000000000003", UserSeeder.Kuba,
            "Kurtka przeciwdeszczowa", "XL", "Kurtki", Top(62, 67, 60));
        await AddAsync("cccccccc-0000-0000-0000-000000000004", UserSeeder.Kuba,
            "Koszula lniana", "L", "Koszule", Top(57, 64, 54));

        await AddAsync("dddddddd-0000-0000-0000-000000000001", UserSeeder.Maja,
            "Jeansy proste", "M", "Spodnie", Bottom(39, 101, 49));
        await AddAsync("dddddddd-0000-0000-0000-000000000002", UserSeeder.Maja,
            "Golf wełniany", "M", "Swetry", Top(50, 60, 47));
        await AddAsync("dddddddd-0000-0000-0000-000000000003", UserSeeder.Maja,
            "Koszulka w paski", "M", "Koszulki", Top(51, 21, 49));
        await AddAsync("dddddddd-0000-0000-0000-000000000004", UserSeeder.Maja,
            "Bluza rozpinana", "L", "Bluzy", Top(56, 63, 53));
        return garments;

        GarmentMeasurement Measure(string type, decimal cm) =>
            new() { MeasurementTypeId = types[type], ValueCm = cm };

        List<GarmentMeasurement> Top(decimal chest, decimal sleeve, decimal waist) =>
            [Measure("ChestWidth", chest), Measure("SleeveLength", sleeve), Measure("WaistWidth", waist)];

        List<GarmentMeasurement> Bottom(decimal waist, decimal leg, decimal hips) =>
            [Measure("WaistWidth", waist), Measure("LegLength", leg), Measure("HipWidth", hips)];

        async Task AddAsync(string key, Guid owner, string name, string size, string category,
            List<GarmentMeasurement> measurements)
        {
            if (!owners.Contains(owner))
                return;

            var id = Guid.Parse(key);
            var garment = await db.Garments.FindAsync(id);
            if (garment == null)
            {
                garment = new Garment
                {
                    Id = id, UserId = owner, Name = name, SizeLabel = size,
                    CategoryId = categories[category], Measurements = measurements
                };
                db.Garments.Add(garment);
            }
            else if (garment.UserId != owner)
                return;
            else if (garment.CategoryId == Category.UnspecifiedId && garment.Name == name)
                garment.CategoryId = categories[category];

            garments.Add(garment);
        }
    }
}
