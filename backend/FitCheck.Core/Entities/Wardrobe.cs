namespace FitCheck.Core.Entities;

public class Wardrobe
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid UserId { get; set; }
    public User User { get; set; } = null!;

    public string Name { get; set; } = string.Empty;

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<WardrobeGarment> WardrobeGarments { get; set; }
        = new List<WardrobeGarment>();
}