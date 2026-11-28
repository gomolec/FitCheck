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

    public DbSet<Garment> Garments => Set<Garment>();

    public DbSet<MeasurementType> MeasurementTypes => Set<MeasurementType>();

    public DbSet<GarmentMeasurement> GarmentMeasurements =>
        Set<GarmentMeasurement>();

    public DbSet<GarmentShareCode> GarmentShareCodes
    => Set<GarmentShareCode>();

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

        modelBuilder.Entity<Garment>(entity =>
        {
            entity.ToTable("garments");

            entity.HasKey(g => g.Id);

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
    }
}