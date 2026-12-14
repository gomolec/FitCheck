namespace FitCheck.Core.Entities;

public class User
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public string Email { get; set; } = string.Empty;

    public string Username { get; set; } = string.Empty;

    public string PasswordHash { get; set; } = string.Empty;

    public string Role { get; set; } = "User";

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<Garment> Garments { get; set; } = new List<Garment>();

    public ICollection<Wardrobe> Wardrobes { get; set; }
    = new List<Wardrobe>();
}