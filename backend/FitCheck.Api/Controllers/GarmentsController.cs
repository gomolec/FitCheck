using System.Security.Claims;
using FitCheck.Api.DTOs.Garments;
using FitCheck.Core.Entities;
using FitCheck.Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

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

    // GET: api/garments
    [HttpGet]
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

    // GET: api/garments/{id}
    [HttpGet("{id:guid}")]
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

    // POST: api/garments
    [HttpPost]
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

    // PUT: api/garments/{id}
    [HttpPut("{id:guid}")]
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

    // DELETE: api/garments/{id}
    [HttpDelete("{id:guid}")]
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