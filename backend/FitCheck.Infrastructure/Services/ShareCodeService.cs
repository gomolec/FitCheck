
using System.Security.Cryptography;
using FitCheck.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Infrastructure.Services;

public interface IShareCodeService
{
    Task<string> GenerateUniqueCodeAsync(
        CancellationToken cancellationToken = default);
}

public class ShareCodeService : IShareCodeService
{
    private readonly ApplicationDbContext _db;

    private const string Alphabet =
        "0123456789ABCDEFGHJKMNPQRSTVWXYZ";

    private const int CodeLength = 8;
    private const int MaxAttempts = 20;

    public ShareCodeService(ApplicationDbContext db)
    {
        _db = db;
    }

    public async Task<string> GenerateUniqueCodeAsync(
        CancellationToken cancellationToken = default)
    {
        for (int attempt = 0; attempt < MaxAttempts; attempt++)
        {
            var code = GenerateCode();

            bool exists = await _db.GarmentShareCodes
                .AnyAsync(x => x.Code == code, cancellationToken);

            if (!exists)
            {
                return code;
            }
        }

        throw new InvalidOperationException(
            "Nie udało się wygenerować unikalnego kodu."
        );
    }

    private static string GenerateCode()
    {
        return string.Create(
            CodeLength,
            Alphabet,
            (chars, alphabet) =>
            {
                for (int i = 0; i < chars.Length; i++)
                {
                    chars[i] = alphabet[
                        RandomNumberGenerator.GetInt32(alphabet.Length)
                    ];
                }
            });
    }
}
