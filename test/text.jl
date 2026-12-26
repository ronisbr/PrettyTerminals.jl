## Description #############################################################################
#
# Tests of the text primitives.
#
############################################################################################

@testset "Text Primitives" verbose = true begin
    plain(lines) = [String(l) for l in lines]

    @testset "Join and Cut" begin
        # The results must be the same as those of the functions of Julia, including the
        # order of the annotations.
        same(a, b) = String(a) == String(b) && annotations(a) == annotations(b)

        line = PT._apply_face(
            styled"é{red:日{bold:本}語} {blue:z}", Face(; slant = :italic)
        )

        for parts in (
            (),
            ("",),
            ("a", SubString("xbé", 2), "日本"),
            (line,),
            (line, " ", line),
            ("│", styled"{red:│}", line, "", styled"{green:end}"),
        )
            expected = Base.annotatedstring(parts...)

            @test PT._concat(parts...) isa PT.StyledLine
            @test same(PT._concat(parts...), expected)
            @test same(PT._concat_all(Any[parts...]), expected)
        end

        indices = collect(eachindex(line))

        for (i, first) in enumerate(indices), last in indices[i:end]
            expected = Base.annotatedstring(line[first:last])

            @test PT._slice(line, first, last) isa PT.StyledLine
            @test same(PT._slice(line, first, last), expected)
        end

        @test isempty(PT._slice(line, 4, 3))

        # The arguments are not changed.
        before = copy(annotations(line))
        PT._apply_face(line, Face(; foreground = :red))
        PT._attach_escape(line, "a", "b")
        PT._concat(line, line)
        @test annotations(line) == before
    end

    @testset "Split" begin
        @test plain(PT._split_lines("a\nb\r\n\nc")) == ["a", "b", "", "c"]
        @test plain(PT._split_lines("")) == [""]
        @test plain(PT._split_lines("a\tb"; tab_width = 2)) == ["a  b"]

        # Annotations must follow the text.
        lines = PT._split_lines(styled"{red:ab\ncd}\te")
        @test plain(lines) == ["ab", "cd    e"]
        @test annotations(lines[1])[1].region == 1:2
        @test annotations(lines[2])[1].region == 1:2
    end

    @testset "Crop" begin
        line = PT._styled("Hello world")

        @test String(PT._crop(line, 20)) == "Hello world"
        @test String(PT._crop(line, 5)) == "Hello"
        @test String(PT._crop(line, 5; mark = "…")) == "Hell…"
        @test String(PT._crop(line, 0)) == ""
        @test String(PT._crop(line, 1; mark = "...")) == "H"

        # Wide characters are never split.
        @test String(PT._crop(PT._styled("日本語"), 3)) == "日"
        @test String(PT._crop(PT._styled("日本語"), 4)) == "日本"

        cropped = PT._crop(styled"{red:Hello} world", 3)
        @test annotations(cropped)[1].region == 1:3
    end

    @testset "Wrap" begin
        wrap(str, w) = plain(PT._wrap(PT._styled(str), w))

        @test wrap("The quick brown fox", 10) == ["The quick", "brown fox"]
        @test wrap("The quick brown fox", 9) == ["The quick", "brown fox"]
        @test wrap("The quick brown fox", 5) == ["The", "quick", "brown", "fox"]
        @test wrap("abcdefghij", 4) == ["abcd", "efgh", "ij"]
        @test wrap("ab   cd", 2) == ["ab", "cd"]
        @test wrap("short", 10) == ["short"]
        @test wrap("", 10) == [""]
        @test wrap("abc", 0) == ["a", "b", "c"]
        @test wrap("日本語 テキスト", 6) == ["日本語", "テキス", "ト"]
        @test wrap("a verylongword b", 6) == ["a", "verylo", "ngword", "b"]

        for w in 1:25,
            str in ("The quick brown fox jumps", "日本語 wide テキスト", "a  b   c")

            @test all(l -> textwidth(l) <= max(w, 2), PT._wrap(PT._styled(str), w))
        end

        # Annotations are kept across the breaks.
        lines = PT._wrap(styled"{bold:The quick brown fox}", 10)
        @test all(l -> length(annotations(l)) == 1, lines)
    end

    @testset "Fit" begin
        fit(str, w, a) = String(PT._fit(PT._styled(str), w, a))

        @test fit("ab", 6, :l) == "ab    "
        @test fit("ab", 6, :r) == "    ab"
        @test fit("ab", 6, :c) == "  ab  "
        @test fit("ab", 5, :c) == " ab  "
        @test fit("abcdef", 3, :l) == "abc"
        @test fit("日本", 3, :l) == "日 "
    end

    @testset "Strip and Faces" begin
        @test String(PT._rstrip_unstyled(PT._styled("ab   "))) == "ab"
        @test String(PT._rstrip_unstyled(styled"ab{red:  } ")) == "ab  "
        @test PT._longest_word_width("a quick 日本語") == 6

        # The applied face goes beneath the existing annotations.
        line = PT._apply_face(styled"a{red:b}", Face(; foreground = :blue))
        @test annotations(line)[1].region == 1:2
        @test annotations(line)[1].value == Face(; foreground = :blue)
        @test annotations(line)[2].value === :red
        @test PT._apply_face("x", nothing) == "x"
    end

    @testset "ANSI Conversion" begin
        line = PT._ansi_to_styled("a\e[1mb\e[0mc\e[31;4md\e[39;24me\e[2Kf")
        @test String(line) == "abcdef"

        annots = annotations(line)
        @test length(annots) == 2
        @test annots[1].region == 2:2
        @test annots[1].value == Face(; weight = :bold)
        @test annots[2].region == 4:4
        @test annots[2].value == Face(; foreground = :red, underline = true)

        line = PT._ansi_to_styled("\e[38;5;196mx\e[48;2;1;2;3my")
        @test String(line) == "xy"
        @test length(annotations(line)) == 2
        @test PT._ansi_to_styled("plain") == "plain"
    end
end
