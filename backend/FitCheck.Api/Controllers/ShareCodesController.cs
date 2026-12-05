using System.Security.Claims;
using FitCheck.Api.DTOs.Garments;
using FitCheck.Core.Entities;
using FitCheck.Infrastructure.Data;
using FitCheck.Infrastructure.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

/// <summary>
/// Endpointy zarządzające kodami udostępniania ubrań należących do zalogowanego użytkownika.
/// </summary>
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

    /// <summary>
    /// Generuje nowy kod udostępniania dla wskazanego ubrania i dezaktywuje jego poprzednie aktywne kody.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Dotyczy wyłącznie ubrania należącego do zalogowanego użytkownika.
    /// Operacja odbywa się w transakcji o poziomie izolacji <c>Serializable</c> i zapisuje dezaktywację starych kodów przed utworzeniem nowego ze względu na unikatowy indeks aktywnego kodu w bazie danych.
    /// Opcjonalnie ustawia datę wygaśnięcia na podstawie <c>ExpiresInDays</c> (w czasie UTC).
    /// </remarks>
    /// <param name="garmentId">Identyfikator ubrania (GUID), dla którego generowany jest kod.</param>
    /// <param name="request">Parametry generowania kodu, w tym opcjonalny czas ważności w dniach.</param>
    /// <param name="cancellationToken">Token anulowania żądania.</param>
    /// <returns>Utworzony kod udostępniania wraz z nagłówkiem lokalizacji publicznego zasobu ubrania.</returns>
    [HttpPost("garments/{garmentId:guid}/share-codes")]
    [ProducesResponseType(typeof(ShareCodeResponse), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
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

    /// <summary>
    /// Pobiera listę wszystkich kodów udostępniania utworzonych dla wskazanego ubrania.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Zwraca kody wyłącznie dla ubrania należącego do zalogowanego użytkownika, posortowane malejąco według daty utworzenia.
    /// </remarks>
    /// <param name="garmentId">Identyfikator ubrania (GUID).</param>
    /// <param name="cancellationToken">Token anulowania żądania.</param>
    /// <returns>Lista kodów udostępniania przypisanych do ubrania.</returns>
    [HttpGet("garments/{garmentId:guid}/share-codes")]
    [ProducesResponseType(typeof(IEnumerable<ShareCodeResponse>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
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

    /// <summary>
    /// Aktywuje lub dezaktywuje wskazany kod udostępniania.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Dotyczy wyłącznie kodu przypisanego do ubrania należącego do zalogowanego użytkownika.
    /// Przy próbie aktywacji (<c>IsActive = true</c>) weryfikuje, czy kod nie wygasł, a następnie dezaktywuje pozostałe aktywne kody tego ubrania.
    /// </remarks>
    /// <param name="id">Identyfikator kodu udostępniania (GUID).</param>
    /// <param name="request">Nowy stan aktywności kodu (<c>IsActive</c>).</param>
    /// <param name="cancellationToken">Token anulowania żądania.</param>
    /// <returns>Zaktualizowane informacje o kodzie udostępniania.</returns>
    [HttpPatch("share-codes/{id:guid}/status")]
    [ProducesResponseType(typeof(ShareCodeResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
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

    /// <summary>
    /// Trwale usuwa wskazany kod udostępniania.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Operacja jest nieodwracalna i dotyczy wyłącznie kodu należącego do ubrania zalogowanego użytkownika.
    /// </remarks>
    /// <param name="id">Identyfikator usuwanego kodu udostępniania (GUID).</param>
    /// <param name="cancellationToken">Token anulowania żądania.</param>
    /// <returns>Brak treści (<c>204 No Content</c>) po pomyślnym usunięciu kodu.</returns>
    [HttpDelete("share-codes/{id:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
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