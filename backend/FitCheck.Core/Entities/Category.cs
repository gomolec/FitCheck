namespace FitCheck.Core.Entities;

public class Category
{
    public static readonly Guid UnspecifiedId = new("e858197a-5bdd-4f7d-98cf-bb6ab80e8b90");

    public Guid Id { get; set; } = Guid.NewGuid();
    public string Name { get; set; } = string.Empty;

    public ICollection<Garment> Garments { get; set; } = new List<Garment>();
}