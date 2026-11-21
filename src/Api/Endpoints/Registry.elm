module Api.Endpoints.Registry exposing (..)

import Extra.Json as Json
import Http
import Json.Decode as Json
import List.Extra


get : { onResult : Result Http.Error Registry -> msg } -> Cmd msg
get props =
    Http.get
        { url = "https://mooboo.tv/files/registry.json"
        , expect = Http.expectJson props.onResult decoder
        }


type alias Registry =
    { movies : List Movie
    , shows : List Show
    , movieSeries : List MovieSeries
    }


decoder : Json.Decoder Registry
decoder =
    Json.map3 Registry
        (Json.field "movies" (Json.list movieDecoder))
        (Json.field "shows" (Json.list showDecoder))
        (Json.field "movie_series" (Json.list movieSeriesDecoder))


type alias Movie =
    { filepath : String
    , title : String
    , tags : List String
    , description : String
    , date : Date
    , resolution : Resolution
    , backdrop : String
    , series : Maybe SeriesRef
    }


movieDecoder : Json.Decoder Movie
movieDecoder =
    Json.succeed Movie
        |> Json.andMap (Json.field "filepath" Json.string)
        |> Json.andMap (Json.field "title" Json.string)
        |> Json.andMap (Json.field "tags" (Json.list Json.string))
        |> Json.andMap (Json.field "description" Json.string)
        |> Json.andMap (Json.field "date" dateDecoder)
        |> Json.andMap (Json.field "resolution" resolutionDecoder)
        |> Json.andMap (Json.field "backdrop" Json.string)
        |> Json.andMap (Json.maybe (Json.field "series" seriesRefDecoder))


type alias Date =
    String


dateDecoder : Json.Decoder Date
dateDecoder =
    Json.string


type alias Resolution =
    String


resolutionDecoder : Json.Decoder Resolution
resolutionDecoder =
    Json.string


type alias SeriesRef =
    { id : String
    , order : Int
    }


seriesRefDecoder : Json.Decoder SeriesRef
seriesRefDecoder =
    Json.map2 SeriesRef
        (Json.field "id" Json.string)
        (Json.field "order" Json.int)


type alias MovieSeries =
    { id : String
    , name : String
    }


movieSeriesDecoder : Json.Decoder MovieSeries
movieSeriesDecoder =
    Json.map2 MovieSeries
        (Json.field "id" Json.string)
        (Json.field "name" Json.string)



-- SHOWS


type alias Show =
    { folder : String
    , name : String
    , tags : List String
    , description : String
    , backdrop : String
    , seasons : List Season
    }


showDecoder : Json.Decoder Show
showDecoder =
    Json.succeed Show
        |> Json.andMap (Json.field "folder" Json.string)
        |> Json.andMap (Json.field "name" Json.string)
        |> Json.andMap (Json.field "tags" (Json.list Json.string))
        |> Json.andMap (Json.field "description" Json.string)
        |> Json.andMap (Json.field "backdrop" Json.string)
        |> Json.andMap (Json.field "seasons" (Json.list seasonDecoder))


type alias Season =
    { num : Int
    , episodes : Int
    , date : Date
    , resolution : Resolution
    }


seasonDecoder : Json.Decoder Season
seasonDecoder =
    Json.succeed Season
        |> Json.andMap (Json.field "num" Json.int)
        |> Json.andMap (Json.field "episodes" Json.int)
        |> Json.andMap (Json.field "date" Json.string)
        |> Json.andMap (Json.field "resolution" resolutionDecoder)



-- GETTERS


findMovieByFilepath : String -> Registry -> Maybe Movie
findMovieByFilepath filepath registry =
    List.Extra.find (\movie -> movie.filepath == filepath) registry.movies


findShowByFolder : String -> Registry -> Maybe Show
findShowByFolder folder registry =
    List.Extra.find (\show -> show.folder == folder) registry.shows


findShowByFolderAndSeason : String -> Int -> Registry -> Maybe ( Show, Season )
findShowByFolderAndSeason folder seasonNum registry =
    case findShowByFolder folder registry of
        Just show ->
            List.Extra.find (\season -> season.num == seasonNum) show.seasons
                |> Maybe.map (\season -> ( show, season ))

        Nothing ->
            Nothing
