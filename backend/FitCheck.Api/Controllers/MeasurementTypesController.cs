using FitCheck.Api.DTOs.Garments;
using FitCheck.Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class MeasurementTypesController : ControllerBase
{
    private readonly ApplicationDbContext _db;

    public MeasurementTypesController(ApplicationDbContext db)
    {
        _db = db;
    }

    // GET: api/measurementtypes
    [HttpGet]
    public async Task<IActionResult> GetAll()
    {
        var measurementTypes = await _db.MeasurementTypes
            .AsNoTracking()
            .OrderBy(m => m.Name)
            .Select(m => new MeasurementTypeResponse
            {
                Id = m.Id,
                Name = m.Name
            })
            .ToListAsync();

        return Ok(measurementTypes);
    }

    // GET: api/measurementtypes/{id}
    [HttpGet("{id:guid}")]
    public async Task<IActionResult> GetById(Guid id)
    {
        var measurementType = await _db.MeasurementTypes
            .AsNoTracking()
            .Where(m => m.Id == id)
            .Select(m => new MeasurementTypeResponse
            {
                Id = m.Id,
                Name = m.Name
            })
            .FirstOrDefaultAsync();

        if (measurementType == null)
            return NotFound(new
            {
                message = "Measurement type not found."
            });

        return Ok(measurementType);
    }
}