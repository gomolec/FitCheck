
using System.Security.Claims;
using FitCheck.Api.DTOs.Garments;
using FitCheck.Api.DTOs.Wardrobes;
using FitCheck.Core.Entities;
using FitCheck.Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Api.Controllers;

[ApiController]
[Route("api/wardrobes")]
[Authorize]
public class WardrobesController : ControllerBase
{
    private readonly ApplicationDbContext _db;

    public WardrobesController(ApplicationDbContext db)
    {
        _db = db;
    }

    private Guid? GetCurrentUserId()
    {
        var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);

        return Guid.TryParse(userId, out var id)
            ? id
            : null;
    }

    /// <summary>
    /// Pobiera wszystkie szafy zalogowanego użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku
    /// <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Zwraca wyłącznie szafy należące do zalogowanego użytkownika.
    /// Każda szafa zawiera również liczbę przypisanych do niej ubrań.
    /// </remarks>
    /// <returns>Lista szaf użytkownika.</returns>
    [HttpGet]
    [ProducesResponseType(typeof(List<WardrobeResponse>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> GetAll(
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var wardrobes = await _db.Wardrobes
            .AsNoTracking()
            .Where(w => w.UserId == userId.Value)
            .OrderByDescending(w => w.CreatedAt)
            .Select(w => new WardrobeResponse
            {
                Id = w.Id,
                Name = w.Name,
                CreatedAt = w.CreatedAt,
                GarmentCount = w.WardrobeGarments.Count
            })
            .ToListAsync(cancellationToken);

        return Ok(wardrobes);
    }

    /// <summary>
    /// Pobiera szczegóły wskazanej szafy użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT.
    /// Można pobrać wyłącznie szafę należącą do zalogowanego użytkownika.
    /// </remarks>
    /// <param name="id">Identyfikator szafy (GUID).</param>
    /// <returns>Szczegóły szafy wraz z liczbą przypisanych ubrań.</returns>
    [HttpGet("{id:guid}")]
    [ProducesResponseType(typeof(WardrobeResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetById(
        Guid id,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var wardrobe = await _db.Wardrobes
            .AsNoTracking()
            .Where(w => w.Id == id && w.UserId == userId.Value)
            .Select(w => new WardrobeResponse
            {
                Id = w.Id,
                Name = w.Name,
                CreatedAt = w.CreatedAt,
                GarmentCount = w.WardrobeGarments.Count
            })
            .FirstOrDefaultAsync(cancellationToken);

        if (wardrobe == null)
            return NotFound();

        return Ok(wardrobe);
    }

    /// <summary>
    /// Tworzy nową szafę dla zalogowanego użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT.
    /// Właściciel szafy jest ustalany na podstawie tokenu.
    /// Nazwa szafy musi zawierać od 1 do 100 znaków.
    /// </remarks>
    /// <param name="request">Dane nowej szafy.</param>
    /// <returns>Utworzona szafa.</returns>
    [HttpPost]
    [ProducesResponseType(typeof(WardrobeResponse), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> Create(
        CreateWardrobeRequest request,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var name = request.Name.Trim();

        if (string.IsNullOrWhiteSpace(name))
            return BadRequest(new { message = "Nazwa szafy nie może być pusta." });

        var wardrobe = new Wardrobe
        {
            UserId = userId.Value,
            Name = name
        };

        _db.Wardrobes.Add(wardrobe);
        await _db.SaveChangesAsync(cancellationToken);

        var response = new WardrobeResponse
        {
            Id = wardrobe.Id,
            Name = wardrobe.Name,
            CreatedAt = wardrobe.CreatedAt,
            GarmentCount = 0
        };

        return CreatedAtAction(
            nameof(GetById),
            new { id = wardrobe.Id },
            response);
    }

    /// <summary>
    /// Aktualizuje nazwę wskazanej szafy użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT.
    /// Można zmienić wyłącznie nazwę szafy należącej do zalogowanego użytkownika.
    /// </remarks>
    /// <param name="id">Identyfikator szafy (GUID).</param>
    /// <param name="request">Nowa nazwa szafy.</param>
    /// <returns>Brak treści (204 No Content) po pomyślnej aktualizacji.</returns>
    [HttpPatch("{id:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Update(
        Guid id,
        UpdateWardrobeRequest request,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var name = request.Name.Trim();

        if (string.IsNullOrWhiteSpace(name))
            return BadRequest(new { message = "Nazwa szafy nie może być pusta." });

        var wardrobe = await _db.Wardrobes
            .FirstOrDefaultAsync(
                w => w.Id == id && w.UserId == userId.Value,
                cancellationToken);

        if (wardrobe == null)
            return NotFound();


        wardrobe.Name = request.Name.Trim();

        await _db.SaveChangesAsync(cancellationToken);

        return NoContent();
    }

    /// <summary>
    /// Usuwa wskazaną szafę użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT.
    /// Usunięcie szafy usuwa powiązania z ubraniami,
    /// ale nie usuwa samych ubrań.
    /// </remarks>
    /// <param name="id">Identyfikator szafy (GUID).</param>
    /// <returns>Brak treści (204 No Content) po pomyślnym usunięciu.</returns>
    [HttpDelete("{id:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(
        Guid id,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var wardrobe = await _db.Wardrobes
            .FirstOrDefaultAsync(
                w => w.Id == id && w.UserId == userId.Value,
                cancellationToken);

        if (wardrobe == null)
            return NotFound();

        _db.Wardrobes.Remove(wardrobe);

        await _db.SaveChangesAsync(cancellationToken);

        return NoContent();
    }

    /// <summary>
    /// Pobiera wszystkie ubrania przypisane do wskazanej szafy.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT.
    /// Zwraca wyłącznie ubrania przypisane do szafy należącej
    /// do zalogowanego użytkownika.
    /// Do odpowiedzi dołączane są również pomiary każdego ubrania.
    /// </remarks>
    /// <param name="id">Identyfikator szafy (GUID).</param>
    /// <returns>Lista ubrań przypisanych do szafy.</returns>
    [HttpGet("{id:guid}/garments")]
    [ProducesResponseType(typeof(List<GarmentResponse>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetGarments(
        Guid id,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var wardrobeExists = await _db.Wardrobes
            .AnyAsync(
                w => w.Id == id && w.UserId == userId.Value,
                cancellationToken);

        if (!wardrobeExists)
            return NotFound();

        var garments = await _db.WardrobeGarments
            .AsNoTracking()
            .Where(wg => wg.WardrobeId == id)
            .Select(wg => wg.Garment)
            .OrderByDescending(g => g.CreatedAt)
            .Select(g => new GarmentResponse
            {
                Id = g.Id,
                Name = g.Name,
                SizeLabel = g.SizeLabel,
                ImageUrl = g.ImageUrl,
                CreatedAt = g.CreatedAt,
                Measurements = g.Measurements
                    .Select(m => new GarmentMeasurementResponse
                    {
                        Id = m.Id,
                        MeasurementTypeId = m.MeasurementTypeId,
                        MeasurementTypeName = m.MeasurementType.Name,
                        ValueCm = m.ValueCm
                    })
                    .ToList()
            })
            .ToListAsync(cancellationToken);

        return Ok(garments);
    }

    /// <summary>
    /// Dodaje ubranie użytkownika do wskazanej szafy.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT.
    /// Zarówno szafa, jak i ubranie muszą należeć do zalogowanego użytkownika.
    /// To samo ubranie może znajdować się w wielu szafach,
    /// ale nie może zostać dodane dwukrotnie do tej samej szafy.
    /// </remarks>
    /// <param name="id">Identyfikator szafy (GUID).</param>
    /// <param name="garmentId">Identyfikator dodawanego ubrania (GUID).</param>
    /// <returns>Brak treści (204 No Content) po pomyślnym dodaniu.</returns>
    [HttpPost("{id:guid}/garments/{garmentId:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> AddGarment(
        Guid id,
        Guid garmentId,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var wardrobeExists = await _db.Wardrobes
            .AnyAsync(
                w => w.Id == id && w.UserId == userId.Value,
                cancellationToken);

        if (!wardrobeExists)
            return NotFound();

        var garmentExists = await _db.Garments
            .AnyAsync(
                g => g.Id == garmentId && g.UserId == userId.Value,
                cancellationToken);

        if (!garmentExists)
            return NotFound();

        var alreadyAdded = await _db.WardrobeGarments
            .AnyAsync(
                wg => wg.WardrobeId == id &&
                      wg.GarmentId == garmentId,
                cancellationToken);

        if (alreadyAdded)
        {
            return Conflict(new
            {
                message = "To ubranie znajduje się już w tej szafie."
            });
        }

        var wardrobeGarment = new WardrobeGarment
        {
            WardrobeId = id,
            GarmentId = garmentId
        };

        _db.WardrobeGarments.Add(wardrobeGarment);

        await _db.SaveChangesAsync(cancellationToken);

        return NoContent();
    }

    /// <summary>
    /// Usuwa przypisanie ubrania do wskazanej szafy.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT.
    /// Usuwane jest wyłącznie powiązanie pomiędzy szafą a ubraniem.
    /// Samo ubranie pozostaje w kolekcji użytkownika.
    /// </remarks>
    /// <param name="id">Identyfikator szafy (GUID).</param>
    /// <param name="garmentId">Identyfikator ubrania (GUID).</param>
    /// <returns>Brak treści (204 No Content) po pomyślnym usunięciu.</returns>
    [HttpDelete("{id:guid}/garments/{garmentId:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> RemoveGarment(
        Guid id,
        Guid garmentId,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();

        if (userId == null)
            return Unauthorized();

        var wardrobeGarment = await _db.WardrobeGarments
            .FirstOrDefaultAsync(
                wg => wg.WardrobeId == id &&
                      wg.GarmentId == garmentId &&
                      wg.Wardrobe.UserId == userId.Value,
                cancellationToken);

        if (wardrobeGarment == null)
            return NotFound();

        _db.WardrobeGarments.Remove(wardrobeGarment);

        await _db.SaveChangesAsync(cancellationToken);

        return NoContent();
    }
}
