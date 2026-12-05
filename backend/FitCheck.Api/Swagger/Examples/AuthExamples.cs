using FitCheck.Api.DTOs.Auth;
using Swashbuckle.AspNetCore.Filters;

namespace FitCheck.Api.Swagger.Examples;

// REGISTER
public class RegisterRequestExample
    : IExamplesProvider<RegisterRequest>
{
    public RegisterRequest GetExamples()
    {
        return new RegisterRequest
        {
            Email = "user@example.com",
            Username = "fitcheck_user",
            Password = "pass"
        };
    }
}

// LOGIN
public class LoginRequestExample
    : IExamplesProvider<LoginRequest>
{
    public LoginRequest GetExamples()
    {
        return new LoginRequest
        {
            Email = "test@example.com",
            Password = "test"
        };
    }
}