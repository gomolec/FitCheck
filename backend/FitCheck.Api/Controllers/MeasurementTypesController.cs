using FitCheck.Api.DTOs.Garments;
using FitCheck.Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

/// <summary>
/// Endpointy udostępniające słownik dostępnych typów pomiarów ubrań.
/// </summary>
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

    /// <summary>
    /// Pobiera listę wszystkich dostępnych typów pomiarów ubrań.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Wyniki są zwracane bez śledzenia zmian przez EF Core i posortowane alfabetycznie po nazwie.
    /// </remarks>
    /// <returns>Lista typów pomiarów (identyfikator oraz nazwa).</returns>
    [HttpGet]
    [ProducesResponseType(typeof(IEnumerable<MeasurementTypeResponse>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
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

    /// <summary>
    /// Pobiera szczegóły wskazanego typu pomiaru ubrania.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Zwraca błąd <c>404 Not Found</c>, jeśli typ pomiaru o podanym identyfikatorze nie istnieje.
    /// </remarks>
    /// <param name="id">Identyfikator typu pomiaru (GUID).</param>
    /// <returns>Szczegóły wybranego typu pomiaru.</returns>
    [HttpGet("{id:guid}")]
    [ProducesResponseType(typeof(MeasurementTypeResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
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