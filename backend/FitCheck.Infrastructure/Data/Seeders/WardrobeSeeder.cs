using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Infrastructure.Data.Seeders;

internal static class WardrobeSeeder
{
    public static async Task SeedAsync(ApplicationDbContext db, List<Garment> garments)
    {
        foreach (var group in garments.GroupBy(g => g.UserId!.Value))
        {
            await AddAsync("Na co dzień", group);
            await AddAsync("Ulubione", group.Take(2));

            async Task AddAsync(string name, IEnumerable<Garment> items)
            {
                if (await db.Wardrobes.AnyAsync(w => w.UserId == group.Key && w.Name == name))
                    return;

                db.Wardrobes.Add(new Wardrobe
                {
                    UserId = group.Key,
                    Name = name,
                    WardrobeGarments = items.Select(g => new WardrobeGarment
                    {
                        GarmentId = g.Id
                    }).ToList()
                });
            }
        }
    }
}
