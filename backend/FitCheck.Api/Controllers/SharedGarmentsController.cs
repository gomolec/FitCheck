using System.Security.Claims;
using FitCheck.Api.DTOs.Garments;
using FitCheck.Core.Entities;
using FitCheck.Core.Matching;
using FitCheck.Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

/// <summary>
/// Publiczne endpointy umożliwiające podgląd udostępnionego ubrania na podstawie kodu udostępniania.
/// </summary>
[ApiController]
[Route("api/shared-garments")]
public class SharedGarmentsController : ControllerBase
{
    private readonly ApplicationDbContext _db;

    public SharedGarmentsController(ApplicationDbContext db)
    {
        _db = db;
    }

    /// <summary>
    /// Pobiera publiczne informacje oraz pomiary ubrania na podstawie kodu udostępniania.
    /// </summary>
    /// <remarks>
    /// Nie wymaga tokenu JWT (<c>[AllowAnonymous]</c>).
    /// Kod jest normalizowany (przycięcie białych znaków i zamiana na wielkie litery) oraz sprawdzany pod kątem aktywności (<c>IsActive == true</c>) i ważności (<c>ExpiresAt == null</c> lub w przyszłości w czasie UTC).
    /// Zwraca błąd <c>404 Not Found</c>, jeśli kod nie istnieje, jest nieaktywny lub wygasł.
    /// </remarks>
    /// <param name="code">Kod udostępniania przypisany do ubrania.</param>
    /// <param name="cancellationToken">Token anulowania żądania.</param>
    /// <returns>Podstawowe dane ubrania (nazwa, rozmiar) oraz lista jego pomiarów w centymetrach.</returns>
    [AllowAnonymous]
    [HttpGet("{code}")]
    [ProducesResponseType(typeof(SharedGarmentResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetByShareCode(
        string code,
        CancellationToken cancellationToken)
    {
        var shareCode = await FindActiveShareCode(code)
            .Select(x => new
            {
                x.Garment.Id,
                x.Garment.Name,
                x.Garment.SizeLabel,
                Measurements = x.Garment.Measurements
                    .Select(m => new SharedGarmentMeasurementResponse
                    {
                        MeasurementTypeName = m.MeasurementType.Name,
                        ValueCm = m.ValueCm
                    })
                    .ToList()
            })
            .FirstOrDefaultAsync(cancellationToken);

        if (shareCode == null)
        {
            return NotFound(new
            {
                message = "Kod jest nieprawidłowy, nieaktywny lub wygasł."
            });
        }

        var response = new SharedGarmentResponse
        {
            Id = shareCode.Id,
            Name = shareCode.Name,
            SizeLabel = shareCode.SizeLabel,
            Measurements = shareCode.Measurements
        };

        return Ok(response);
    }

    /// <summary>
    /// Compares the garment shared by code with a garment owned by the authenticated user.
    /// </summary>
    [Authorize]
    [HttpGet("{code}/fit")]
    [ProducesResponseType(typeof(FitComparison), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<FitComparison>> CompareFit(
        string code,
        [FromQuery] Guid referenceGarmentId,
        CancellationToken cancellationToken)
    {
        if (!Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var userId))
            return Unauthorized();

        if (referenceGarmentId == Guid.Empty)
            return BadRequest(new { message = "A reference garment ID is required." });

        var reference = await _db.Garments.AsNoTracking()
            .Include(g => g.Category)
            .Include(g => g.Measurements)
                .ThenInclude(m => m.MeasurementType)
            .FirstOrDefaultAsync(g => g.Id == referenceGarmentId && g.UserId == userId, cancellationToken);

        if (reference == null)
            return NotFound(new { code = "referenceGarmentNotFound" });

        var shareCode = await FindActiveShareCode(code)
            .Include(x => x.Garment)
                .ThenInclude(g => g.Category)
            .Include(x => x.Garment)
                .ThenInclude(g => g.Measurements)
                .ThenInclude(m => m.MeasurementType)
            .FirstOrDefaultAsync(cancellationToken);

        if (shareCode == null)
            return NotFound(new { code = "shareCodeNotFound" });

        return Ok(FitMatchingEngine.Compare(shareCode.Garment, reference));
    }

    private IQueryable<GarmentShareCode> FindActiveShareCode(string code)
    {
        var normalizedCode = code.Trim().ToUpperInvariant();
        return _db.GarmentShareCodes.AsNoTracking()
            .Where(x => x.Code == normalizedCode && x.IsActive &&
                (x.ExpiresAt == null || x.ExpiresAt > DateTime.UtcNow));
    }
}
