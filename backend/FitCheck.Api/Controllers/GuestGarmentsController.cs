
using FitCheck.Api.DTOs.Garments;
using FitCheck.Core.Entities;
using FitCheck.Infrastructure.Data;
using FitCheck.Infrastructure.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

/// <summary>
/// Endpointy pozwalające gościom dodawać ubrania bez logowania.
/// </summary>
[ApiController]
[Route("api/guest/garments")]
[AllowAnonymous]
public class GuestGarmentsController : ControllerBase
{
    private readonly ApplicationDbContext _db;
    private readonly IShareCodeService _shareCodeService;

    public GuestGarmentsController(
        ApplicationDbContext db,
        IShareCodeService shareCodeService)
    {
        _db = db;
        _shareCodeService = shareCodeService;
    }

    /// <summary>
    /// Dodaje anonimowe ubranie i generuje kod udostępniania.
    /// </summary>
    /// <remarks>
    /// Nie wymaga tokenu JWT.
    /// Ubranie nie zostaje przypisane do konta użytkownika.
    /// Kod jest aktywny i nie wygasa.
    /// </remarks>
    /// <param name="request">Dane ubrania i jego pomiary.</param>
    /// <param name="cancellationToken">Token anulowania żądania.</param>
    /// <returns>Utworzone ubranie oraz kod udostępniania.</returns>
    [HttpPost]
    [ProducesResponseType(typeof(GuestGarmentResponse), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> Create(
        [FromBody] CreateGarmentRequest request,
        CancellationToken cancellationToken)
    {
        var measurements = request.Measurements ?? new();

        // Sprawdzenie, czy typy pomiarów istnieją.
        var measurementTypeIds = measurements
            .Select(x => x.MeasurementTypeId)
            .ToList();

        if (measurementTypeIds.Distinct().Count() != measurementTypeIds.Count)
        {
            return BadRequest(new
            {
                message = "Nie można dodać tego samego typu pomiaru więcej niż raz."
            });
        }

        if (measurements.Any(x => x.ValueCm <= 0))
        {
            return BadRequest(new
            {
                message = "Wartości pomiarów muszą być większe od zera."
            });
        }

        var existingTypeIds = await _db.MeasurementTypes
            .Where(x => measurementTypeIds.Contains(x.Id))
            .Select(x => x.Id)
            .ToListAsync(cancellationToken);

        if (existingTypeIds.Count != measurementTypeIds.Count)
        {
            return BadRequest(new
            {
                message = "Jeden lub więcej typów pomiarów nie istnieje."
            });
        }

        // Tworzenie anonimowego ubrania.
        var garment = new Garment
        {
            UserId = null,
            Name = request.Name,
            SizeLabel = request.SizeLabel,
            ImageUrl = request.ImageUrl,
            CreatedAt = DateTime.UtcNow
        };

        foreach (var measurement in measurements)
        {
            garment.Measurements.Add(new GarmentMeasurement
            {
                MeasurementTypeId = measurement.MeasurementTypeId,
                ValueCm = measurement.ValueCm
            });
        }

        // Generowanie kodu udostępniania.
        var code = await _shareCodeService.GenerateUniqueCodeAsync(
            cancellationToken);

        var shareCode = new GarmentShareCode
        {
            Garment = garment,
            Code = code,
            IsActive = true,
            CreatedAt = DateTime.UtcNow,
            ExpiresAt = null
        };

        await using var transaction =
            await _db.Database.BeginTransactionAsync(cancellationToken);

        try
        {
            _db.Garments.Add(garment);
            _db.GarmentShareCodes.Add(shareCode);

            await _db.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }
        catch
        {
            await transaction.RollbackAsync(cancellationToken);
            throw;
        }

        var response = new GuestGarmentResponse
        {
            GarmentId = garment.Id,
            ShareCode = shareCode.Code,
            IsGuest = true,
            ExpiresAt = shareCode.ExpiresAt
        };

        return Created(
            $"/api/shared-garments/{shareCode.Code}",
            response);
    }
}

/// <summary>
/// Odpowiedź po utworzeniu ubrania przez gościa.
/// </summary>
public class GuestGarmentResponse
{
    public Guid GarmentId { get; set; }
    public string ShareCode { get; set; } = string.Empty;
    public bool IsGuest { get; set; }
    public DateTime? ExpiresAt { get; set; }
}
