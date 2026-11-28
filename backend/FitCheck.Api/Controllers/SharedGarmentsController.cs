
using FitCheck.Api.DTOs.Garments;
using FitCheck.Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

[ApiController]
[Route("api/shared-garments")]
public class SharedGarmentsController : ControllerBase
{
    private readonly ApplicationDbContext _db;

    public SharedGarmentsController(ApplicationDbContext db)
    {
        _db = db;
    }

    // GET /api/shared-garments/{code}
    [AllowAnonymous]
    [HttpGet("{code}")]
    public async Task<IActionResult> GetByShareCode(
        string code,
        CancellationToken cancellationToken)
    {
        var normalizedCode = code.Trim().ToUpperInvariant();

        var shareCode = await _db.GarmentShareCodes
            .AsNoTracking()
            .Where(x =>
                x.Code == normalizedCode &&
                x.IsActive &&
                (x.ExpiresAt == null ||
                 x.ExpiresAt > DateTime.UtcNow))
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
}
