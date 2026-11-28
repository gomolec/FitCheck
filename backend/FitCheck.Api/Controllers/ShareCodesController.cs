
using System.Security.Claims;
using FitCheck.Api.DTOs.Garments;
using FitCheck.Core.Entities;
using FitCheck.Infrastructure.Data;
using FitCheck.Infrastructure.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

[ApiController]
[Route("api")]
[Authorize]
public class ShareCodesController : ControllerBase
{
    private readonly ApplicationDbContext _db;
    private readonly IShareCodeService _shareCodeService;

    public ShareCodesController(
        ApplicationDbContext db,
        IShareCodeService shareCodeService)
    {
        _db = db;
        _shareCodeService = shareCodeService;
    }

    private Guid GetCurrentUserId()
    {
        var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);

        if (!Guid.TryParse(userId, out var parsedUserId))
        {
            throw new UnauthorizedAccessException();
        }

        return parsedUserId;
    }

    // POST /api/garments/{garmentId}/share-codes
    // Generuje nowy kod i dezaktywuje poprzedni.
    [HttpPost("garments/{garmentId:guid}/share-codes")]
    public async Task<IActionResult> Create(
        Guid garmentId,
        CreateShareCodeRequest request,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        var garment = await _db.Garments
            .FirstOrDefaultAsync(
                g => g.Id == garmentId && g.UserId == userId,
                cancellationToken);

        if (garment == null)
        {
            return NotFound(new { message = "Nie znaleziono ubrania." });
        }

        // Transakcja zabezpiecza zmianę aktywnego kodu.
        await using var transaction =
            await _db.Database.BeginTransactionAsync(
                System.Data.IsolationLevel.Serializable,
                cancellationToken);

        var previousCodes = await _db.GarmentShareCodes
            .Where(x => x.GarmentId == garmentId && x.IsActive)
            .ToListAsync(cancellationToken);

        foreach (var previousCode in previousCodes)
        {
            previousCode.IsActive = false;
        }

        // Zapisujemy dezaktywację przed dodaniem nowego kodu,
        // ponieważ baza ma unikatowy indeks aktywnego kodu na ubranie.
        await _db.SaveChangesAsync(cancellationToken);

        var code = await _shareCodeService.GenerateUniqueCodeAsync(
            cancellationToken);

        var shareCode = new GarmentShareCode
        {
            GarmentId = garmentId,
            Code = code,
            IsActive = true,
            CreatedAt = DateTime.UtcNow,
            ExpiresAt = request.ExpiresInDays.HasValue
                ? DateTime.UtcNow.AddDays(request.ExpiresInDays.Value)
                : null
        };

        _db.GarmentShareCodes.Add(shareCode);

        await _db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        return CreatedAtAction(
            nameof(SharedGarmentsController.GetByShareCode),
            "SharedGarments",
            new { code = shareCode.Code },
            MapToResponse(shareCode));
    }

    // GET /api/garments/{garmentId}/share-codes
    // Lista kodów konkretnego ubrania.
    [HttpGet("garments/{garmentId:guid}/share-codes")]
    public async Task<IActionResult> GetForGarment(
        Guid garmentId,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        var garmentExists = await _db.Garments
            .AnyAsync(
                g => g.Id == garmentId && g.UserId == userId,
                cancellationToken);

        if (!garmentExists)
        {
            return NotFound(new { message = "Nie znaleziono ubrania." });
        }

        var codes = await _db.GarmentShareCodes
            .AsNoTracking()
            .Where(x => x.GarmentId == garmentId)
            .OrderByDescending(x => x.CreatedAt)
            .ToListAsync(cancellationToken);

        return Ok(codes.Select(MapToResponse));
    }

    // PATCH /api/share-codes/{id}/status
    // Aktywacja lub dezaktywacja kodu.
    [HttpPatch("share-codes/{id:guid}/status")]
    public async Task<IActionResult> UpdateStatus(
        Guid id,
        UpdateShareCodeStatusRequest request,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        var shareCode = await _db.GarmentShareCodes
            .Include(x => x.Garment)
            .FirstOrDefaultAsync(
                x => x.Id == id && x.Garment.UserId == userId,
                cancellationToken);

        if (shareCode == null)
        {
            return NotFound(new { message = "Nie znaleziono kodu." });
        }

        if (request.IsActive)
        {
            if (shareCode.ExpiresAt.HasValue &&
                shareCode.ExpiresAt.Value <= DateTime.UtcNow)
            {
                return BadRequest(new
                {
                    message = "Kod wygasł. Wygeneruj nowy kod."
                });
            }

            // Dezaktywujemy pozostałe kody tego ubrania.
            var otherActiveCodes = await _db.GarmentShareCodes
                .Where(x =>
                    x.GarmentId == shareCode.GarmentId &&
                    x.Id != shareCode.Id &&
                    x.IsActive)
                .ToListAsync(cancellationToken);

            foreach (var otherCode in otherActiveCodes)
            {
                otherCode.IsActive = false;
            }
        }

        await _db.SaveChangesAsync(cancellationToken);

        shareCode.IsActive = request.IsActive;

        await _db.SaveChangesAsync(cancellationToken);

        return Ok(MapToResponse(shareCode));
    }

    // DELETE /api/share-codes/{id}
    // Usunięcie kodu.
    [HttpDelete("share-codes/{id:guid}")]
    public async Task<IActionResult> Delete(
        Guid id,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        var shareCode = await _db.GarmentShareCodes
            .Include(x => x.Garment)
            .FirstOrDefaultAsync(
                x => x.Id == id && x.Garment.UserId == userId,
                cancellationToken);

        if (shareCode == null)
        {
            return NotFound(new { message = "Nie znaleziono kodu." });
        }

        _db.GarmentShareCodes.Remove(shareCode);

        await _db.SaveChangesAsync(cancellationToken);

        return NoContent();
    }

    private static ShareCodeResponse MapToResponse(
        GarmentShareCode code)
    {
        return new ShareCodeResponse
        {
            Id = code.Id,
            GarmentId = code.GarmentId,
            Code = code.Code,
            IsActive = code.IsActive,
            CreatedAt = code.CreatedAt,
            ExpiresAt = code.ExpiresAt,
            IsExpired = code.ExpiresAt.HasValue &&
                        code.ExpiresAt.Value <= DateTime.UtcNow
        };
    }
}
