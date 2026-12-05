using System.Security.Claims;
using FitCheck.Api.DTOs.Garments;
using FitCheck.Core.Entities;
using FitCheck.Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

/// <summary>
/// Endpointy zarządzające garderobą oraz pomiarami ubrań zalogowanego użytkownika.
/// </summary>
[ApiController]
[Route("api/[controller]")]
[Authorize]
public class GarmentsController : ControllerBase
{
    private readonly ApplicationDbContext _db;

    public GarmentsController(ApplicationDbContext db)
    {
        _db = db;
    }

    private Guid? GetCurrentUserId()
    {
        var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);

        return Guid.TryParse(userId, out var id) ? id : null;
    }

    /// <summary>
    /// Pobiera listę wszystkich ubrań należących do zalogowanego użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Zwraca wyłącznie ubrania przypisane do bieżącego użytkownika, posortowane malejąco według daty utworzenia, wraz z pomiarami.
    /// </remarks>
    /// <returns>Lista ubrań użytkownika wraz z przypisanymi pomiarami.</returns>
    [HttpGet]
    [ProducesResponseType(typeof(IEnumerable<GarmentResponse>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> GetMyGarments()
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var garments = await _db.Garments
            .AsNoTracking()
            .Where(g => g.UserId == userId)
            .Include(g => g.Measurements)
                .ThenInclude(m => m.MeasurementType)
            .OrderByDescending(g => g.CreatedAt)
            .ToListAsync();

        return Ok(garments.Select(MapToResponse));
    }

    /// <summary>
    /// Pobiera szczegóły wskazanego ubrania należącego do zalogowanego użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Zwraca błąd <c>404 Not Found</c>, jeśli ubranie nie istnieje lub należy do innego użytkownika.
    /// </remarks>
    /// <param name="id">Identyfikator ubrania (GUID).</param>
    /// <returns>Szczegóły ubrania wraz z listą pomiarów.</returns>
    [HttpGet("{id:guid}")]
    [ProducesResponseType(typeof(GarmentResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetGarment(Guid id)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var garment = await _db.Garments
            .AsNoTracking()
            .Include(g => g.Measurements)
                .ThenInclude(m => m.MeasurementType)
            .FirstOrDefaultAsync(g => g.Id == id && g.UserId == userId);

        if (garment == null)
            return NotFound(new { message = "Garment not found." });

        return Ok(MapToResponse(garment));
    }

    /// <summary>
    /// Dodaje nowe ubranie wraz z pomiarami do garderoby zalogowanego użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Weryfikuje, czy identyfikatory typów pomiarów są niepuste, unikalne i istnieją w bazie danych, a wartości w centymetrach są większe od zera.
    /// </remarks>
    /// <param name="request">Dane nowego ubrania oraz lista jego pomiarów.</param>
    /// <returns>Utworzone ubranie wraz z nagłówkiem lokalizacji nowego zasobu.</returns>
    [HttpPost]
    [ProducesResponseType(typeof(GarmentResponse), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> CreateGarment(
        CreateGarmentRequest request)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        if (!await ValidateMeasurements(request.Measurements))
            return BadRequest(new
            {
                message = "One or more measurement types are invalid or duplicated."
            });

        var garment = new Garment
        {
            Id = Guid.NewGuid(),
            UserId = userId.Value,
            Name = request.Name?.Trim(),
            SizeLabel = request.SizeLabel?.Trim(),
            ImageUrl = request.ImageUrl?.Trim(),
            CreatedAt = DateTime.UtcNow,
            Measurements = request.Measurements.Select(m =>
                new GarmentMeasurement
                {
                    Id = Guid.NewGuid(),
                    MeasurementTypeId = m.MeasurementTypeId,
                    ValueCm = m.ValueCm
                }).ToList()
        };

        _db.Garments.Add(garment);

        await _db.SaveChangesAsync();

        var createdGarment = await _db.Garments
            .AsNoTracking()
            .Include(g => g.Measurements)
                .ThenInclude(m => m.MeasurementType)
            .FirstAsync(g => g.Id == garment.Id);

        return CreatedAtAction(
            nameof(GetGarment),
            new { id = garment.Id },
            MapToResponse(createdGarment));
    }

    /// <summary>
    /// Aktualizuje dane oraz komplet pomiarów wskazanego ubrania użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Dotyczy wyłącznie ubrania należącego do zalogowanego użytkownika.
    /// Dotychczasowe pomiary ubrania zostają zastąpione nową listą z żądania po uprzedniej walidacji.
    /// </remarks>
    /// <param name="id">Identyfikator aktualizowanego ubrania (GUID).</param>
    /// <param name="request">Zaktualizowane dane ubrania oraz nowa lista pomiarów.</param>
    /// <returns>Brak treści (<c>204 No Content</c>) po pomyślnej aktualizacji.</returns>
    [HttpPut("{id:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> UpdateGarment(
        Guid id,
        CreateGarmentRequest request)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var garment = await _db.Garments
            .Include(g => g.Measurements)
            .FirstOrDefaultAsync(g => g.Id == id && g.UserId == userId);

        if (garment == null)
            return NotFound(new { message = "Garment not found." });

        if (!await ValidateMeasurements(request.Measurements))
            return BadRequest(new
            {
                message = "One or more measurement types are invalid or duplicated."
            });

        garment.Name = request.Name?.Trim();
        garment.SizeLabel = request.SizeLabel?.Trim();
        garment.ImageUrl = request.ImageUrl?.Trim();

        // Replace existing measurements with the new list.
        _db.GarmentMeasurements.RemoveRange(garment.Measurements);

        garment.Measurements = request.Measurements.Select(m =>
            new GarmentMeasurement
            {
                Id = Guid.NewGuid(),
                GarmentId = garment.Id,
                MeasurementTypeId = m.MeasurementTypeId,
                ValueCm = m.ValueCm
            }).ToList();

        await _db.SaveChangesAsync();

        return NoContent();
    }

    /// <summary>
    /// Usuwa wskazane ubranie z garderoby zalogowanego użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Operacja jest nieodwracalna i dotyczy wyłącznie ubrania należącego do bieżącego użytkownika.
    /// </remarks>
    /// <param name="id">Identyfikator usuwanego ubrania (GUID).</param>
    /// <returns>Brak treści (<c>204 No Content</c>) po pomyślnym usunięciu ubrania.</returns>
    [HttpDelete("{id:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> DeleteGarment(Guid id)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var garment = await _db.Garments
            .FirstOrDefaultAsync(g => g.Id == id && g.UserId == userId);

        if (garment == null)
            return NotFound(new { message = "Garment not found." });

        _db.Garments.Remove(garment);

        await _db.SaveChangesAsync();

        return NoContent();
    }

    private async Task<bool> ValidateMeasurements(
        List<GarmentMeasurementRequest> measurements)
    {
        var ids = measurements
            .Select(m => m.MeasurementTypeId)
            .ToList();

        if (ids.Any(id => id == Guid.Empty))
            return false;

        if (ids.Distinct().Count() != ids.Count)
            return false;

        if (measurements.Any(m => m.ValueCm <= 0))
            return false;

        var existingCount = await _db.MeasurementTypes
            .CountAsync(m => ids.Contains(m.Id));

        return existingCount == ids.Count;
    }

    private static GarmentResponse MapToResponse(Garment garment)
    {
        return new GarmentResponse
        {
            Id = garment.Id,
            CategoryId = garment.CategoryId,
            Name = garment.Name,
            SizeLabel = garment.SizeLabel,
            ImageUrl = garment.ImageUrl,
            CreatedAt = garment.CreatedAt,
            Measurements = garment.Measurements.Select(m =>
                new GarmentMeasurementResponse
                {
                    Id = m.Id,
                    MeasurementTypeId = m.MeasurementTypeId,
                    MeasurementTypeName = m.MeasurementType.Name,
                    ValueCm = m.ValueCm
                }).ToList()
        };
    }
}