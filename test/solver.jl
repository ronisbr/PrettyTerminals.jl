## Description #############################################################################
#
# Tests of the size solver.
#
############################################################################################

@testset "Size Solver" verbose = true begin
    # Shorthand: sizes, (minimum, maximum) pairs, and the total length.
    function solve(sizes, limits, total)
        ms = PT.Measurement[PT.Measurement(lo, hi) for (lo, hi) in limits]
        return PT._solve_sizes(PT.AbstractSize[sizes...], ms, total)
    end

    @testset "Split by Weight" begin
        @test PT._split_by_weight(10, [1, 1]) == [5, 5]
        @test PT._split_by_weight(10, [1, 2]) == [3, 7]
        @test PT._split_by_weight(10, [1, 1, 1]) == [4, 3, 3]
        @test PT._split_by_weight(0, [1, 2]) == [0, 0]
        @test PT._split_by_weight(7, Int[]) == Int[]
        @test PT._split_by_weight(5, [0, 0]) == [0, 0]

        for amount in 0:40, weights in ([1, 2, 3], [5, 1], [1, 1, 1, 1], [7])
            @test sum(PT._split_by_weight(amount, weights)) == amount
        end
    end

    @testset "Enough Space" begin
        # Fixed and fit items take what they need; fill items share the rest by weight.
        @test solve((PT.Fixed(10), PT.Fill(1)), ((10, 10), (1, 5)), 40) == [10, 30]
        @test solve((PT.Fit(), PT.Fill(1), PT.Fill(2)), ((2, 8), (1, 1), (1, 1)), 38) ==
            [8, 10, 20]
        @test solve((PT.Fraction(1 // 4), PT.Fill(1)), ((1, 50), (1, 1)), 40) == [10, 30]
        @test solve((PT.Fit(), PT.Fit()), ((1, 5), (1, 7)), 40) == [5, 7]

        # A fraction never goes below the minimum of the item.
        @test solve((PT.Fraction(1 // 10), PT.Fill(1)), ((8, 50), (1, 1)), 40) == [8, 32]
    end

    @testset "Missing Space" begin
        # Fit items shrink in proportion to their slack.
        @test solve((PT.Fit(), PT.Fit()), ((10, 30), (10, 20)), 35) == [20, 15]
        @test sum(solve((PT.Fit(), PT.Fit(), PT.Fit()), ((1, 9), (1, 9), (1, 9)), 20)) == 20

        # Fill items fall to their minimum.
        @test solve((PT.Fit(), PT.Fill(1)), ((10, 30), (4, 8)), 20) == [16, 4]

        # Over-constrained: the result exceeds the total and the caller crops.
        @test solve((PT.Fixed(30), PT.Fixed(30)), ((30, 30), (30, 30)), 40) == [30, 30]
        @test solve((PT.Fit(), PT.Fit()), ((10, 30), (10, 20)), 5) == [10, 10]
    end

    @testset "Determinism" begin
        args = (
            (PT.Fit(), PT.Fill(3), PT.Fraction(1 // 3), PT.Fill(1)),
            ((3, 9), (1, 2), (2, 40), (1, 2)),
            47,
        )
        @test solve(args...) == solve(args...)
        @test sum(solve(args...)) == 47
    end
end
