using Test, CSV, DataFrames, RoofHugger, PurlinLine

db(f) = CSV.read(joinpath(@__DIR__, "..", "database", f), DataFrame)
purlin_data, roof_hugger_data = db("Purlins.csv"), db("Huggers.csv")
existing_deck_data, new_deck_data = db("Existing_Deck.csv"), db("New_Deck.csv")

function run_case(spans, laps, spacing, ffw, types, assign, dir)
    pl = RoofHugger.UI.existing_roof_UI_mapper(spans, laps, spacing, 1/12, purlin_data, "PBR 22 gauge", existing_deck_data,
                                               ffw, "Clip-mounted", types, assign, dir)
    rh = RoofHugger.UI.retrofit_UI_mapper(pl, roof_hugger_data, "Model C 4.5 16g", "Vertical Rib SS 18 24 gauge", new_deck_data,
                                          "PBR 22 gauge", existing_deck_data, [(29500.0, 0.30, 55.0, 70.0)], dir)
    return pl, rh
end
psf(x) = x * 1000 * 144

@testset "RoofHugger" begin

    @testset "beam solvers are PlautBeamElement / PlautBeamColumnElement" begin
        @test Base.identify_package(RoofHugger, "ThinWalledBeam") === nothing
        @test Base.identify_package(RoofHugger, "ThinWalledBeamColumn") === nothing
        @test isdefined(RoofHugger, :PlautBeamElement)
        @test isdefined(RoofHugger, :PlautBeamColumnElement)
        @test hasmethod(RoofHugger.plaut_beam_solve, Tuple{Any, Any, Any, Any})
    end

    @testset "1 span: statics and capacity" begin
        for (dir, p_ex, p_rh) in (("gravity", 11.309, 16.941), ("uplift", -10.254, -15.205))
            pl, rh = run_case((25.0), (), 5.0, 10.0, ("Z8x2.5 060", "none"), (1), dir)
            @test psf(pl.applied_pressure) ≈ p_ex rtol = 2e-3
            @test psf(rh.applied_pressure) ≈ p_rh rtol = 2e-3

            #Reactions carry the line load; midspan moment is qL²/8.
            q = rh.applied_pressure * rh.inputs.spacing
            L = 25.0 * 12
            z = rh.model.inputs.z
            θ = q < 0 ? 0.0 : deg2rad(rh.inputs.roof_slope)   #no slope component under uplift
            #End reactions are the finite-difference end shears, which run 2-3% low (also in PurlinLine).
            @test abs(sum(rh.support_reactions.Fyy)) ≈ abs(q) * L * cos(θ) rtol = 0.04
            @test abs(rh.internal_forces.Mxx[argmin(abs.(z .- L/2))]) ≈ abs(q) * L^2 / 8 rtol = 0.03
        end
    end

    @testset "3 span lapped, per-segment sections" begin
        for (dir, p_ex, p_rh) in (("gravity", 21.275, 27.664), ("uplift", -23.404, -34.755))
            pl, rh = run_case((25.0, 25.0, 25.0), (2.0, 2.0, 2.0, 2.0), 4.0, 16.0, ("Z8x2.5 060", "Z8x2.5 075"), (2, 1, 2), dir)
            @test psf(pl.applied_pressure) ≈ p_ex rtol = 2e-3
            @test psf(rh.applied_pressure) ≈ p_rh rtol = 2e-3

            #Lap ends (324, 576 in): the main beam moment is continuous across the section change (no
            #finite-difference spike), i.e. close to the linear interpolation of its neighbours.
            z, M = rh.model.inputs.z, rh.internal_forces.Mxx
            for x in (324.0, 576.0)
                i = argmin(abs.(z .- x))
                Mlin = M[i-1] + (M[i+1] - M[i-1]) * (z[i] - z[i-1]) / (z[i+1] - z[i-1])
                @test abs(M[i] - Mlin) < 0.05 * abs(M[i])
            end
        end
    end

end
