using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace FitCheck.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddWardrobes : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "wardrobes",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    UserId = table.Column<Guid>(type: "uuid", nullable: false),
                    Name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_wardrobes", x => x.Id);
                    table.ForeignKey(
                        name: "FK_wardrobes_users_UserId",
                        column: x => x.UserId,
                        principalTable: "users",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "wardrobe_garments",
                columns: table => new
                {
                    WardrobeId = table.Column<Guid>(type: "uuid", nullable: false),
                    GarmentId = table.Column<Guid>(type: "uuid", nullable: false),
                    AddedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_wardrobe_garments", x => new { x.WardrobeId, x.GarmentId });
                    table.ForeignKey(
                        name: "FK_wardrobe_garments_garments_GarmentId",
                        column: x => x.GarmentId,
                        principalTable: "garments",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_wardrobe_garments_wardrobes_WardrobeId",
                        column: x => x.WardrobeId,
                        principalTable: "wardrobes",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_wardrobe_garments_GarmentId",
                table: "wardrobe_garments",
                column: "GarmentId");

            migrationBuilder.CreateIndex(
                name: "IX_wardrobes_UserId",
                table: "wardrobes",
                column: "UserId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "wardrobe_garments");

            migrationBuilder.DropTable(
                name: "wardrobes");
        }
    }
}
