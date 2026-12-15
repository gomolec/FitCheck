using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Infrastructure.Data.Seeders;

internal static class UserSeeder
{
    internal static readonly Guid Test = new("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa");
    internal static readonly Guid Anna = new("bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb");
    internal static readonly Guid Kuba = new("cccccccc-cccc-cccc-cccc-cccccccccccc");
    internal static readonly Guid Maja = new("dddddddd-dddd-dddd-dddd-dddddddddddd");

    public static async Task SeedAsync(ApplicationDbContext db)
    {
        await AddAsync(Test, "TestUser", "test@example.com", "test");
        await AddAsync(Anna, "Anna", "anna@fitcheck.com", "FitCheck123!");
        await AddAsync(Kuba, "Kuba", "kuba@example.com", "FitCheck123!");
        await AddAsync(Maja, "Maja", "maja@example.com", "FitCheck123!");

        async Task AddAsync(Guid id, string name, string email, string password)
        {
            if (await db.Users.AnyAsync(u => u.Id == id || u.Email == email))
                return;

            db.Users.Add(new User
            {
                Id = id, Username = name, Email = email,
                PasswordHash = BCrypt.Net.BCrypt.HashPassword(password)
            });
        }
    }
}
