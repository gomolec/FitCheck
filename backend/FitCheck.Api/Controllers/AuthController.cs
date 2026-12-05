using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using FitCheck.Api.DTOs.Auth;
using FitCheck.Core.Entities;
using FitCheck.Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Swashbuckle.AspNetCore.Filters;
using FitCheck.Api.Swagger.Examples;


namespace FitCheck.Api.Controllers;

/// <summary>
/// Endpointy obsługujące rejestrację, logowanie oraz pobieranie danych zalogowanego użytkownika.
/// </summary>
[ApiController]
[Route("api/[controller]")]
public class AuthController : ControllerBase
{
    private readonly ApplicationDbContext _db;
    private readonly IConfiguration _configuration;

    public AuthController(
        ApplicationDbContext db,
        IConfiguration configuration)
    {
        _db = db;
        _configuration = configuration;
    }

    /// <summary>
    /// Rejestruje nowe konto użytkownika i zwraca token JWT.
    /// </summary>
    /// <remarks>
    /// Nie wymaga tokenu JWT.
    /// Adres e-mail jest normalizowany (przycięcie białych znaków i zamiana na małe litery).
    /// Nowe konto otrzymuje domyślną rolę <c>User</c>, a hasło jest haszowane algorytmem BCrypt.
    /// </remarks>
    /// <param name="request">Dane rejestracyjne nowego użytkownika (nazwa, e-mail, hasło).</param>
    /// <returns>Token dostępowy JWT, czas wygaśnięcia oraz dane utworzonego użytkownika.</returns>
    [HttpPost("register")]
    [SwaggerRequestExample(
    typeof(RegisterRequest),
    typeof(RegisterRequestExample))]
    [AllowAnonymous]
    [ProducesResponseType(typeof(AuthResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> Register(RegisterRequest request)
    {
        var email = request.Email.Trim().ToLowerInvariant();

        var existingUser = await _db.Users
            .AnyAsync(u => u.Email == email);

        if (existingUser)
        {
            return Conflict(new { message = "Email is already registered." });
        }

        var user = new User
        {
            Id = Guid.NewGuid(),
            Username = request.Username.Trim(),
            Email = email,
            PasswordHash = BCrypt.Net.BCrypt.HashPassword(request.Password),
            Role = "User",
            CreatedAt = DateTime.UtcNow
        };

        _db.Users.Add(user);
        await _db.SaveChangesAsync();

        return Ok(CreateAuthResponse(user));
    }

    /// <summary>
    /// Loguje użytkownika na podstawie adresu e-mail i hasła oraz zwraca token JWT.
    /// </summary>
    /// <remarks>
    /// Nie wymaga tokenu JWT.
    /// Weryfikuje poprawność hasła względem haszu zapisanego w bazie danych (BCrypt).
    /// W przypadku błędnych danych logowania zwraca status 401 bez ujawniania, czy konto istnieje.
    /// </remarks>
    /// <param name="request">Dane logowania użytkownika (e-mail oraz hasło).</param>
    /// <returns>Token dostępowy JWT, typ tokenu, czas wygaśnięcia oraz dane użytkownika.</returns>
    [HttpPost("login")]
    [SwaggerRequestExample(
    typeof(LoginRequest),
    typeof(LoginRequestExample))]
    [AllowAnonymous]
    [ProducesResponseType(typeof(AuthResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> Login(LoginRequest request)
    {
        var email = request.Email.Trim().ToLowerInvariant();

        var user = await _db.Users
            .FirstOrDefaultAsync(u => u.Email == email);

        if (user == null ||
            !BCrypt.Net.BCrypt.Verify(request.Password, user.PasswordHash))
        {
            return Unauthorized(new
            {
                message = "Invalid email or password."
            });
        }

        return Ok(CreateAuthResponse(user));
    }

    /// <summary>
    /// Zwraca profil aktualnie uwierzytelnionego użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Identyfikator użytkownika odczytywany jest z oświadczenia (claim) <c>NameIdentifier</c>.
    /// </remarks>
    /// <returns>Podstawowe dane zalogowanego użytkownika (ID, nazwa, e-mail, rola).</returns>
    [HttpGet("me")]
    [Authorize]
    [ProducesResponseType(typeof(UserResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Me()
    {
        var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);

        if (!Guid.TryParse(userId, out var id))
        {
            return Unauthorized();
        }

        var user = await _db.Users
            .AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == id);

        if (user == null)
        {
            return NotFound();
        }

        return Ok(new UserResponse
        {
            Id = user.Id,
            Username = user.Username,
            Email = user.Email,
            Role = user.Role
        });
    }

    private AuthResponse CreateAuthResponse(User user)
    {
        var jwtKey = _configuration["Jwt:Key"]
            ?? throw new InvalidOperationException("Missing JWT Key");

        var issuer = _configuration["Jwt:Issuer"]
            ?? throw new InvalidOperationException("Missing JWT Issuer");

        var audience = _configuration["Jwt:Audience"]
            ?? throw new InvalidOperationException("Missing JWT Audience");

        var expiresInMinutes =
            _configuration.GetValue<int>("Jwt:ExpiresInMinutes", 60);

        var expiresAt = DateTime.UtcNow.AddMinutes(expiresInMinutes);

        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, user.Id.ToString()),
            new Claim(ClaimTypes.Name, user.Username),
            new Claim(ClaimTypes.Email, user.Email),
            new Claim(ClaimTypes.Role, user.Role)
        };

        var key = new SymmetricSecurityKey(
            Encoding.UTF8.GetBytes(jwtKey));

        var credentials = new SigningCredentials(
            key,
            SecurityAlgorithms.HmacSha256);

        var token = new JwtSecurityToken(
            issuer: issuer,
            audience: audience,
            claims: claims,
            expires: expiresAt,
            signingCredentials: credentials
        );

        return new AuthResponse
        {
            AccessToken = new JwtSecurityTokenHandler()
                .WriteToken(token),
            TokenType = "Bearer",
            ExpiresAt = expiresAt,
            User = new UserResponse
            {
                Id = user.Id,
                Username = user.Username,
                Email = user.Email,
                Role = user.Role
            }
        };
    }

    /// <summary>
    /// Zmienia hasło zalogowanego użytkownika.
    /// </summary>
    /// <remarks>
    /// Wymaga poprawnego tokenu JWT w nagłówku
    /// <c>Authorization: Bearer &lt;token&gt;</c>.
    /// Użytkownik musi podać aktualne hasło oraz nowe hasło.
    /// Nowe hasło jest zapisywane w bazie wyłącznie w postaci hasha BCrypt.
    /// </remarks>
    /// /// <param name="cancellationToken">Token anulowania operacji.</param>
    /// <param name="request">Aktualne i nowe hasło użytkownika.</param>
    /// <returns>Brak treści (204 No Content) po pomyślnej zmianie hasła.</returns>
    [Authorize]
    [HttpPost("change-password")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> ChangePassword(
        ChangePasswordRequest request,
        CancellationToken cancellationToken)
    {
        var userIdClaim = User.FindFirstValue(ClaimTypes.NameIdentifier);

        if (!Guid.TryParse(userIdClaim, out var userId))
            return Unauthorized();

        var user = await _db.Users
            .FirstOrDefaultAsync(
                u => u.Id == userId,
                cancellationToken);

        if (user == null)
            return NotFound();

        if (!BCrypt.Net.BCrypt.Verify(
            request.CurrentPassword,
            user.PasswordHash))
        {
            return BadRequest(new
            {
                message = "Aktualne hasło jest nieprawidłowe."
            });
        }

        if (request.CurrentPassword == request.NewPassword)
        {
            return BadRequest(new
            {
                message = "Nowe hasło musi być inne niż aktualne."
            });
        }

        user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(
            request.NewPassword);

        await _db.SaveChangesAsync(cancellationToken);

        return NoContent();
    }

    
}