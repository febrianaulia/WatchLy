const movies = (title, filters) => ({ title, type: 'movie', filters });
const series = (title, filters) => ({ title, type: 'tv', filters });

// The same rows and order as WatchLyShelf in the Apple apps. Numbers are TMDB ids for genres, networks, and companies.
export const shelves = [
  movies('Action Movies', { with_genres: 28 }),
  series('Korean Dramas', { with_genres: 18, with_original_language: 'ko' }),
  movies('Horror Movies', { with_genres: 27 }),
  series('Series from Netflix', { with_networks: 213 }),
  movies('Comedy Movies', { with_genres: 35 }),
  series('Crime Series', { with_genres: 80 }),
  movies('Marvel Studios Movies', { with_companies: 420 }),
  series('Chinese Dramas', { with_genres: 18, with_original_language: 'zh' }),
  movies('Science Fiction Movies', { with_genres: 878 }),
  series('Series from HBO', { with_networks: 49 }),
  movies('Romance Movies', { with_genres: 10749 }),
  movies('Korean Movies', { with_original_language: 'ko' }),
  series('Sci-Fi & Fantasy Series', { with_genres: 10765 }),
  movies('Animated Movies', { with_genres: 16 }),
  movies('Thriller Movies', { with_genres: 53 }),
  series('Series from Disney+', { with_networks: 2739 }),
  movies('Hindi Movies', { with_original_language: 'hi' }),
  series('Comedy Series', { with_genres: 35 }),
  movies('Adventure Movies', { with_genres: 12 }),
  series('Thai Series', { with_original_language: 'th' }),
  movies('Family Movies', { with_genres: 10751 }),
  series('Turkish Dramas', { with_genres: 18, with_original_language: 'tr' }),
  movies('Movies from the 2000s', { 'primary_release_date.gte': '2000-01-01', 'primary_release_date.lte': '2009-12-31' }),
  movies('Movies from the 1990s', { 'primary_release_date.gte': '1990-01-01', 'primary_release_date.lte': '1999-12-31' }),
  series('Reality Series', { with_genres: 10764 }),
  movies('Documentaries', { with_genres: 99 }),
];

export const indonesian = {
  movie: { with_origin_country: 'ID', with_original_language: 'id' },
  tv: { with_origin_country: 'ID' },
};
export const anime = { with_genres: 16, with_original_language: 'ja' };
