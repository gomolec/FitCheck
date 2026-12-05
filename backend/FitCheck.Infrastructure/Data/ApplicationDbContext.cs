using FitCheck.Core.Entities;
using Microsoft.EntityFrameworkCore;

namespace FitCheck.Infrastructure.Data;

public class ApplicationDbContext : DbContext
{
    public ApplicationDbContext(DbContextOptions<ApplicationDbContext> options)
        : base(options)
    {
    }

    public DbSet<User> Users => Set<User>();

    public DbSet<Category> Categories => Set<Category>();

    public DbSet<Garment> Garments => Set<Garment>();

    public DbSet<MeasurementType> MeasurementTypes => Set<MeasurementType>();

    public DbSet<GarmentMeasurement> GarmentMeasurements =>
        Set<GarmentMeasurement>();

    public DbSet<GarmentShareCode> GarmentShareCodes
    => Set<GarmentShareCode>();

    public DbSet<Wardrobe> Wardrobes => Set<Wardrobe>();

    public DbSet<WardrobeGarment> WardrobeGarments
        => Set<WardrobeGarment>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        modelBuilder.Entity<User>(entity =>
        {
            entity.ToTable("users");

            entity.HasKey(u => u.Id);

            entity.Property(u => u.Email)
                .IsRequired()
                .HasMaxLength(255);

            entity.Property(u => u.Username)
                .IsRequired()
                .HasMaxLength(100);

            entity.Property(u => u.PasswordHash)
                .IsRequired();

            entity.Property(u => u.Role)
                .IsRequired()
                .HasMaxLength(50);

            entity.Property(u => u.CreatedAt)
                .IsRequired();
        });

        modelBuilder.Entity<Category>(entity =>
        {
            entity.ToTable("categories");

            entity.HasKey(c => c.Id);
            entity.Property(c => c.Id).HasColumnName("id");
            entity.Property(c => c.Name)
                .HasColumnName("name")
                .HasColumnType("character varying")
                .IsRequired();

            entity.HasData(new { Id = Category.UnspecifiedId, Name = "Bez kategorii" });
        });

        modelBuilder.Entity<Garment>(entity =>
        {
            entity.ToTable("garments");

            entity.HasKey(g => g.Id);
            entity.Property(g => g.CategoryId).HasColumnName("category_id");

            entity.HasOne(g => g.Category)
                .WithMany(c => c.Garments)
                .HasForeignKey(g => g.CategoryId)
                .OnDelete(DeleteBehavior.Restrict);

            entity.Property(g => g.Name)
                .HasMaxLength(150);

            entity.Property(g => g.SizeLabel)
                .HasMaxLength(50);

            entity.Property(g => g.ImageUrl)
                .HasMaxLength(1000);

            entity.Property(g => g.CreatedAt)
                .IsRequired();

            entity.HasOne(g => g.User)
                .WithMany(u => u.Garments)
                .HasForeignKey(g => g.UserId)
                .OnDelete(DeleteBehavior.SetNull);
        });

        modelBuilder.Entity<MeasurementType>(entity =>
        {
            entity.ToTable("measurement_types");

            entity.HasKey(m => m.Id);

            entity.Property(m => m.Name)
                .IsRequired()
                .HasMaxLength(100);
        });

        modelBuilder.Entity<GarmentMeasurement>(entity =>
        {
            entity.ToTable("garment_measurements");

            entity.HasKey(m => m.Id);

            entity.Property(m => m.ValueCm)
                .HasPrecision(10, 2);

            entity.HasOne(m => m.Garment)
                .WithMany(g => g.Measurements)
                .HasForeignKey(m => m.GarmentId)
                .OnDelete(DeleteBehavior.Cascade);

            entity.HasOne(m => m.MeasurementType)
                .WithMany(t => t.GarmentMeasurements)
                .HasForeignKey(m => m.MeasurementTypeId)
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<GarmentShareCode>(entity =>
        {
            entity.ToTable("garment_share_codes");

            entity.HasKey(x => x.Id);

            entity.Property(x => x.Code)
                .IsRequired()
                .HasMaxLength(8);

            entity.HasIndex(x => x.Code)
                .IsUnique();

            entity.Property(x => x.IsActive)
                .IsRequired();

            entity.HasOne(x => x.Garment)
                .WithMany(g => g.ShareCodes)
                .HasForeignKey(x => x.GarmentId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<Wardrobe>(entity =>
{
    entity.ToTable("wardrobes");

    entity.HasKey(x => x.Id);

    entity.Property(x => x.Name)
        .IsRequired()
        .HasMaxLength(100);

    entity.Property(x => x.CreatedAt)
        .IsRequired();

    entity.HasOne(x => x.User)
        .WithMany(x => x.Wardrobes)
        .HasForeignKey(x => x.UserId)
        .OnDelete(DeleteBehavior.Cascade);
    });

        modelBuilder.Entity<WardrobeGarment>(entity =>
        {
            entity.ToTable("wardrobe_garments");

            entity.HasKey(x => new
            {
                x.WardrobeId,
                x.GarmentId
            });

            entity.Property(x => x.AddedAt)
                .IsRequired();

            entity.HasOne(x => x.Wardrobe)
                .WithMany(x => x.WardrobeGarments)
                .HasForeignKey(x => x.WardrobeId)
                .OnDelete(DeleteBehavior.Cascade);

            entity.HasOne(x => x.Garment)
                .WithMany()
                .HasForeignKey(x => x.GarmentId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }
}