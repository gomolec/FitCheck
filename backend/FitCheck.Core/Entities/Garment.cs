namespace FitCheck.Core.Entities;

public class Garment
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid? UserId { get; set; }

    public User? User { get; set; }

    public Guid CategoryId { get; set; } = Category.UnspecifiedId;

    public Category Category { get; set; } = null!;

    public string? Name { get; set; }

    public string? SizeLabel { get; set; }

    public string? ImageUrl { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<GarmentShareCode> ShareCodes { get; set; }
    = new List<GarmentShareCode>();

    public ICollection<GarmentMeasurement> Measurements { get; set; }
        = new List<GarmentMeasurement>();
}