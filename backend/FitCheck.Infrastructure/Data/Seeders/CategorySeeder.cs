using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Infrastructure.Data.Seeders;

internal static class CategorySeeder
{
    public static async Task<Dictionary<string, Guid>> SeedAsync(ApplicationDbContext db)
    {
        string[] names = ["Spodnie", "Bluzy", "Koszulki", "Koszule", "Kurtki", "Swetry"];
        var result = new Dictionary<string, Guid>();
        foreach (var name in names)
        {
            var category = await db.Categories.FirstOrDefaultAsync(c => c.Name == name);
            if (category == null)
            {
                category = new Category { Name = name };
                db.Categories.Add(category);
            }
            result.Add(name, category.Id);
        }
        return result;
    }
}
