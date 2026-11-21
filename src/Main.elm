module Main exposing (main)

import Api.Endpoints.Registry exposing (Registry)
import Api.Response exposing (Response)
import Browser
import Browser.Events
import Browser.Navigation
import Components.AvPlayVideo
import Html exposing (..)
import Html.Attributes as Attr exposing (..)
import Http
import Json.Decode as Json
import Process
import Task
import Tizen.RemoteControl as RemoteControl
import Url
import Url.Builder
import Url.Parser exposing ((</>))



-- PROGRAM


type alias Flags =
    { device : Device
    , window : Size
    }


decoder : Json.Decoder Flags
decoder =
    Json.map2 Flags
        (Json.field "device" deviceDecoder)
        (Json.field "window" sizeDecoder)


type Device
    = WebBrowser
    | Tv


deviceDecoder : Json.Decoder Device
deviceDecoder =
    Json.string
        |> Json.andThen
            (\str ->
                case str of
                    "TV" ->
                        Json.succeed Tv

                    "WEB_BROWSER" ->
                        Json.succeed WebBrowser

                    _ ->
                        Json.fail ("Unrecognized device: " ++ str)
            )


type alias Size =
    { width : Int
    , height : Int
    }


sizeDecoder : Json.Decoder Size
sizeDecoder =
    Json.map2 Size
        (Json.field "width" Json.int)
        (Json.field "height" Json.int)


main : Program Json.Value Model Msg
main =
    Browser.application
        { init = init
        , update = update
        , view = view
        , subscriptions = subscriptions
        , onUrlChange = UrlChanged
        , onUrlRequest = UrlRequested
        }



-- MODEL


type alias Model =
    { key : Browser.Navigation.Key
    , url : Url.Url
    , device : Device
    , viewport : Size
    , video : Maybe Components.AvPlayVideo.VideoStatus
    , isPlaying : Bool
    , isWithinThreeSecondsOfLastAction : Bool
    , actionId : Int
    , registry : Response Registry
    }


init : Json.Value -> Url.Url -> Browser.Navigation.Key -> ( Model, Cmd Msg )
init json url key =
    let
        flags : Flags
        flags =
            case Json.decodeValue decoder json of
                Ok f ->
                    f

                Err _ ->
                    -- TODO: I should tell somebody about this
                    -- if it happens, instead of pretending i got
                    -- good flags.
                    { device = WebBrowser
                    , window = Size 0 0
                    }
    in
    ( { url = url
      , key = key
      , device = flags.device
      , viewport = flags.window
      , video = Nothing
      , isPlaying = False
      , actionId = 0
      , isWithinThreeSecondsOfLastAction = False
      , registry = Api.Response.Loading
      }
    , Api.Endpoints.Registry.get
        { onResult = GotRegistryResponse
        }
    )



-- UPDATE


type Msg
    = UrlChanged Url.Url
    | UrlRequested Browser.UrlRequest
    | VideoStatusChanged Components.AvPlayVideo.VideoStatus
    | RemoteButtonPressed RemoteControl.Key
    | ClearTimer ActionId
    | WindowResized Int Int
    | GotRegistryResponse (Result Http.Error Api.Endpoints.Registry.Registry)


type alias ActionId =
    -- I increment a number on each action so if my timer goes off
    -- i know if this was the most recent action
    Int


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        UrlRequested (Browser.Internal url) ->
            ( model
            , Browser.Navigation.pushUrl model.key (Url.toString url)
            )

        UrlRequested (Browser.External href) ->
            ( model
            , Browser.Navigation.load href
            )

        UrlChanged url ->
            ( { model | url = url }, Cmd.none )

        GotRegistryResponse result ->
            ( { model | registry = Api.Response.fromResult result }
            , Cmd.none
            )

        WindowResized w h ->
            ( { model | viewport = Size w h }
            , Cmd.none
            )

        VideoStatusChanged status ->
            ( { model | video = Just status }
            , Cmd.none
            )

        RemoteButtonPressed RemoteControl.Play ->
            onRemoteAction { model | isPlaying = True }

        RemoteButtonPressed RemoteControl.Pause ->
            onRemoteAction { model | isPlaying = False }

        RemoteButtonPressed RemoteControl.Select ->
            onRemoteAction { model | isPlaying = not model.isPlaying }

        ClearTimer actionId ->
            if actionId == model.actionId then
                ( { model | isWithinThreeSecondsOfLastAction = False }
                , Cmd.none
                )

            else
                ( model, Cmd.none )

        RemoteButtonPressed _ ->
            ( model
            , Cmd.none
            )


onRemoteAction : Model -> ( Model, Cmd Msg )
onRemoteAction model =
    ( { model
        | actionId = model.actionId + 1
        , isWithinThreeSecondsOfLastAction = True
      }
    , Process.sleep 3000
        |> Task.perform (\_ -> ClearTimer (model.actionId + 1))
    )


subscriptions : Model -> Sub Msg
subscriptions model =
    Sub.batch
        [ RemoteControl.subscriptions RemoteButtonPressed
        , Browser.Events.onResize WindowResized
        ]



-- VIEW


view : Model -> Browser.Document Msg
view model =
    { title = "MooBoo TV"
    , body =
        case toRoute model.url of
            Home ->
                case model.registry of
                    Api.Response.Loading ->
                        [ Html.text "Loading..." ]

                    Api.Response.Failure reason ->
                        [ Html.text "Something went wrong..." ]

                    Api.Response.Success registry ->
                        [ Html.h1 [] [ Html.text "MooBoo TV" ]
                        , Html.section []
                            [ Html.h3 [] [ Html.text "Movies" ]
                            , registry.movies
                                |> List.sortBy .date
                                |> List.reverse
                                |> List.map
                                    (\movie ->
                                        Html.div []
                                            [ Html.a
                                                [ Attr.href ("/movies/" ++ String.dropRight 4 movie.filepath)
                                                ]
                                                [ Html.text movie.title ]
                                            ]
                                    )
                                |> Html.p []
                            ]
                        , Html.section []
                            [ Html.h3 [] [ Html.text "TV Shows" ]
                            , registry.shows
                                |> List.sortBy (.seasons >> List.head >> Maybe.map .date >> Maybe.withDefault "???")
                                |> List.reverse
                                |> List.map
                                    (\show ->
                                        Html.div []
                                            [ Html.a
                                                [ Attr.href ("/shows/" ++ show.folder)
                                                ]
                                                [ Html.text show.name ]
                                            ]
                                    )
                                |> Html.p []
                            ]
                        ]

            MoviePlayer filepath ->
                [ viewVideoPlayer
                    { device = model.device
                    , viewport = model.viewport
                    , isPlaying = model.isPlaying
                    , filepath =
                        Url.Builder.crossOrigin "https://mooboo.tv"
                            [ "files"
                            , "movies"
                            ]
                            []
                            ++ "/"
                            ++ (filepath ++ ".mp4")
                    , backdrop =
                        model.registry
                            |> Api.Response.andThenMaybe
                                (\registry ->
                                    case Api.Endpoints.Registry.findMovieByFilepath (filepath ++ ".mp4") registry of
                                        Just movie ->
                                            Just movie.backdrop

                                        Nothing ->
                                            Nothing
                                )
                    }
                ]

            TvShow folder ->
                case
                    model.registry
                        |> Api.Response.andThenMaybe
                            (Api.Endpoints.Registry.findShowByFolder folder)
                of
                    Just show ->
                        [ Html.h1 [] [ Html.text show.name ]
                        , Html.ol []
                            (show.seasons
                                |> List.map
                                    (\{ num } ->
                                        Html.li []
                                            [ Html.a
                                                [ Attr.href
                                                    (Url.Builder.absolute
                                                        [ "shows", folder, String.fromInt num ]
                                                        []
                                                    )
                                                ]
                                                [ Html.text ("Season " ++ String.fromInt num)
                                                ]
                                            ]
                                    )
                            )
                        ]

                    Nothing ->
                        []

            TvShowSeason folder seasonNum ->
                case
                    model.registry
                        |> Api.Response.andThenMaybe
                            (Api.Endpoints.Registry.findShowByFolderAndSeason
                                folder
                                seasonNum
                            )
                of
                    Just ( show, season ) ->
                        [ Html.h1 [] [ Html.text (show.name ++ " (Season " ++ String.fromInt season.num ++ ")") ]
                        , Html.ol []
                            (List.range 1 season.episodes
                                |> List.map
                                    (\num ->
                                        Html.li []
                                            [ Html.a
                                                [ Attr.href
                                                    (Url.Builder.absolute
                                                        [ "shows", folder, String.fromInt seasonNum, String.fromInt num ]
                                                        []
                                                    )
                                                ]
                                                [ Html.text ("Episode " ++ String.fromInt num)
                                                ]
                                            ]
                                    )
                            )
                        ]

                    Nothing ->
                        []

            TvShowPlayer folder seasonNum episodeNum ->
                [ viewVideoPlayer
                    { device = model.device
                    , viewport = model.viewport
                    , isPlaying = model.isPlaying
                    , filepath =
                        Url.Builder.crossOrigin "https://mooboo.tv"
                            [ "files"
                            , "shows"
                            , folder
                            , "S" ++ String.fromInt seasonNum
                            , "E" ++ String.padLeft 2 '0' (String.fromInt episodeNum) ++ ".mp4"
                            ]
                            []
                    , backdrop =
                        model.registry
                            |> Api.Response.andThenMaybe
                                (\registry ->
                                    case Api.Endpoints.Registry.findShowByFolderAndSeason folder seasonNum registry of
                                        Just ( show, _ ) ->
                                            Just show.backdrop

                                        Nothing ->
                                            Nothing
                                )
                    }
                ]

            NotFound ->
                [ Html.text "404" ]

    -- [ Html.text (Debug.toString model.viewport)
    -- ]
    -- List.concat
    -- [
    --     , [ div
    --             [ style "position" "fixed"
    --             , style "z-index" "2"
    --             , style "bottom" "10vh"
    --             , style "left" "50%"
    --             , style "transform" "translateX(-50%)"
    --             ]
    --             (case model.video of
    --                 Just (Components.AvPlayVideo.Success _) ->
    --                     [ if model.isPlaying then
    --                         if model.isWithinThreeSecondsOfLastAction then
    --                             text "▶️"
    --                         else
    --                             text ""
    --                       else
    --                         text "⏸️"
    --                     ]
    --                 _ ->
    --                     [ text (Debug.toString model.video) ]
    --             )
    --       ]
    -- ]
    }



-- URL ROUTING


type Route
    = Home
    | MoviePlayer String
    | TvShow String
    | TvShowSeason String Int
    | TvShowPlayer String Int Int
    | NotFound


toRoute : Url.Url -> Route
toRoute url =
    url
        |> Url.Parser.parse
            (Url.Parser.oneOf
                [ Url.Parser.top
                    |> Url.Parser.map Home
                , Url.Parser.map MoviePlayer
                    (Url.Parser.s "movies" </> Url.Parser.string)
                , Url.Parser.map TvShow
                    (Url.Parser.s "shows" </> Url.Parser.string)
                , Url.Parser.map TvShowSeason
                    (Url.Parser.s "shows" </> Url.Parser.string </> Url.Parser.int)
                , Url.Parser.map TvShowPlayer
                    (Url.Parser.s "shows" </> Url.Parser.string </> Url.Parser.int </> Url.Parser.int)
                ]
            )
        |> Maybe.withDefault NotFound


viewVideoPlayer :
    { device : Device
    , viewport : Size
    , isPlaying : Bool
    , filepath : String
    , backdrop : Maybe String
    }
    -> Html Msg
viewVideoPlayer props =
    case props.device of
        Tv ->
            Components.AvPlayVideo.view
                [ Components.AvPlayVideo.path props.filepath
                , Components.AvPlayVideo.onStatusChange VideoStatusChanged
                , Components.AvPlayVideo.playing props.isPlaying
                ]

        WebBrowser ->
            video
                (List.concat
                    [ [ src props.filepath
                      , controls True
                      , width props.viewport.width
                      ]
                    , case props.backdrop of
                        Just url ->
                            [ poster url ]

                        Nothing ->
                            []
                    ]
                )
                []
