using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace FitCheck.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddGarmentsAndMeasurements : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_users_Email",
                table: "users");

            migrationBuilder.RenameColumn(
                name: "Name",
                table: "users",
                newName: "Username");

            migrationBuilder.CreateTable(
                name: "garments",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    UserId = table.Column<Guid>(type: "uuid", nullable: true),
                    Name = table.Column<string>(type: "character varying(150)", maxLength: 150, nullable: true),
                    SizeLabel = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: true),
                    ImageUrl = table.Column<string>(type: "character varying(1000)", maxLength: 1000, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_garments", x => x.Id);
                    table.ForeignKey(
                        name: "FK_garments_users_UserId",
                        column: x => x.UserId,
                        principalTable: "users",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateTable(
                name: "measurement_types",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_measurement_types", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "garment_measurements",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    GarmentId = table.Column<Guid>(type: "uuid", nullable: false),
                    MeasurementTypeId = table.Column<Guid>(type: "uuid", nullable: false),
                    ValueCm = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_garment_measurements", x => x.Id);
                    table.ForeignKey(
                        name: "FK_garment_measurements_garments_GarmentId",
                        column: x => x.GarmentId,
                        principalTable: "garments",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_garment_measurements_measurement_types_MeasurementTypeId",
                        column: x => x.MeasurementTypeId,
                        principalTable: "measurement_types",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "IX_garment_measurements_GarmentId",
                table: "garment_measurements",
                column: "GarmentId");

            migrationBuilder.CreateIndex(
                name: "IX_garment_measurements_MeasurementTypeId",
                table: "garment_measurements",
                column: "MeasurementTypeId");

            migrationBuilder.CreateIndex(
                name: "IX_garments_UserId",
                table: "garments",
                column: "UserId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "garment_measurements");

            migrationBuilder.DropTable(
                name: "garments");

            migrationBuilder.DropTable(
                name: "measurement_types");

            migrationBuilder.RenameColumn(
                name: "Username",
                table: "users",
                newName: "Name");

            migrationBuilder.CreateIndex(
                name: "IX_users_Email",
                table: "users",
                column: "Email",
                unique: true);
        }
    }
}
